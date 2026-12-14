class AttachmentVisibility
  def self.public?(blob, seen = Set.new)
    return false unless seen.add?(blob.id)

    references?(blob, public_only: true) || blob.attachments.any? do |attachment|
      case attachment.record_type
      when "ActiveStorage::VariantRecord", "ActiveStorage::Blob"
        owner = attachment.record
        original = owner.is_a?(ActiveStorage::VariantRecord) ? owner.blob : owner
        original && public?(original, seen)
      end
    end
  end

  def self.references?(blob, public_only: false)
    # Rows can outlive a cleared body. Conversely, imported bodies may lack rows.
    # Use both as candidate sources, then resolve the actual signed embeds.
    ids = ActiveStorage::Attachment.where(blob_id: blob.id, record_type: "ActionText::RichText", name: "embeds").select(:record_id)
    matches = ->(text) { (!public_only || published?(text)) && text.body&.attachables&.include?(blob) }
    return true if ActionText::RichText.where(id: ids).any?(&matches)

    ActionText::RichText.where("strpos(body, ?) > 0", blob.attachable_sgid).any?(&matches)
  end

  def self.published?(text)
    case record = text.record
    when Post
      text.name == "body" && record.visible?
    when Page
      text.name == "content"
    else
      false
    end
  end
end
