class PendingStorageDeletion < ApplicationRecord
  RETENTION = 7.days

  def self.sweep
    cutoff = RETENTION.ago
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
      next unless blob && !blob.attachments.exists?

      create!(key: blob.key, service_name: blob.service_name)
      blob.destroy!
    end
  rescue ActiveRecord::InvalidForeignKey
    # A reference won the race. The deletion request rolled back with the blob.
  end

  def remove_files!
    service = ActiveStorage::Blob.services.fetch(service_name)
    service.delete(key)
    service.delete_prefixed("variants/#{key}/")
    destroy!
  end
end
