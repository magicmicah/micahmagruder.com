class PendingStorageDeletion < ApplicationRecord
  RETENTION = 7.days

  def self.sweep
    cutoff = RETENTION.ago
    # Older Rails saves could leave embeds on a completely cleared body.
    ActionText::RichText.where("body IS NULL OR body = ''").where(updated_at: ...cutoff)
      .joins(:embeds_attachments).distinct.find_each do |text|
      text.with_lock do
        text.embeds.detach if text.body.blank? && text.updated_at < cutoff
      end
    end

    ActiveStorage::Blob.unattached.where(created_at: ...cutoff).find_each do |candidate|
      claim(candidate.id, cutoff)
    end

    failures = []
    find_each do |pending|
      pending.remove_files!
    rescue StandardError => error
      Rails.logger.error("Storage deletion #{pending.id} failed (#{error.class})")
      failures << pending.id
    end
    raise "Retry storage deletions #{failures.join(', ')}" if failures.any?
  end

  def self.claim(id, cutoff)
    transaction do
      # PostgreSQL's attachment FK takes a conflicting key-share lock.
      blob = ActiveStorage::Blob.lock.where(created_at: ...cutoff).find_by(id: id)
      next if !blob || blob.attachments.exists? || AttachmentVisibility.references?(blob)

      # Detach generated files transactionally. This lets the same retained,
      # retryable sweep collect them instead of an asynchronous Rails purge.
      blob.variant_records.each { |variant| variant.image.detach }
      blob.preview_image.detach if blob.preview_image.attached?

      create!(key: blob.key, service_name: blob.service_name)
      blob.destroy!
    end
  rescue ActiveRecord::InvalidForeignKey
    # A reference won the race. The deletion request rolled back with the blob.
  end

  def remove_files!
    service = ActiveStorage::Blob.services.fetch(service_name)
    service.delete(key)
    service.delete("#{key}.upload")
    # DiskService.delete_prefixed uses rm_rf, which can suppress failures.
    directory = service.path_for("variants/#{key}/")
    remove_variants!(directory)
    destroy!
  end

  private
    def remove_variants!(directory)
      # lstat raises for permission errors where File.exist? can return false.
      FileUtils.remove_entry(directory) if present_on_disk?(directory)
      raise IOError, "Variant directory still present" if present_on_disk?(directory)
    end

    def present_on_disk?(directory)
      File.lstat(directory)
    rescue Errno::ENOENT
      false
    end
end
