class AttachmentVisibility
  def self.public?(blob, seen = Set.new)
    return false unless seen.add?(blob.id)

    ActiveStorage::Attachment.where(blob_id: blob.id).any? do |attachment|
      case owner = attachment.record
      when ActionText::RichText
        record = owner.record
        record.is_a?(Page) || (record.is_a?(Post) && record.visible?)
      when ActiveStorage::VariantRecord
        public?(owner.blob, seen)
      when ActiveStorage::Blob
        public?(owner, seen)
      end
    end
  end
end
