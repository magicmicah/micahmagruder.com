class EditorUpload
  MAX_BYTES = 10.megabytes
  TYPES = %w[image/jpeg image/png image/gif image/webp application/pdf].freeze

  def self.allowed?(size, type)
    size.is_a?(Integer) && size.between?(1, MAX_BYTES) && TYPES.include?(type)
  end

  def self.valid_body?(io, blob)
    io.size == blob.byte_size && Marcel::MimeType.for(io) == blob.content_type
  ensure
    io.rewind
  end
end
