class EditorUpload
  MAX_BYTES = 10.megabytes
  TYPES = %w[image/jpeg image/png image/gif image/webp application/pdf].freeze

  def self.allowed?(size, type)
    size.is_a?(Integer) && size.between?(1, MAX_BYTES) && TYPES.include?(type)
  end

  def self.valid_body?(io, blob)
    return false unless io.size == blob.byte_size && Marcel::MimeType.for(io) == blob.content_type

    io.rewind
    Digest::MD5.base64digest(io.read) == blob.checksum
  ensure
    io.rewind
  end

  def self.publish!(blob, input)
    blob.with_lock do
      raise ActiveStorage::IntegrityError unless allowed?(blob.byte_size, blob.content_type)

      path = blob.service.path_for(blob.key)
      FileUtils.mkdir_p(File.dirname(path))
      # One staging name per locked row also bounds leftovers after a crash.
      stage = "#{path}.upload"
      begin
        File.open(stage, "w+b", 0o600) do |file|
          IO.copy_stream(input, file, blob.byte_size + 1)
          file.flush
          file.rewind
          raise ActiveStorage::IntegrityError unless valid_body?(file, blob)

          file.fsync
        end

        if File.file?(path) && File.open(path, "rb") { |file| valid_body?(file, blob) }
          raise ActiveStorage::IntegrityError unless FileUtils.compare_file(path, stage)
        else
          File.rename(stage, path)
        end
      ensure
        File.delete(stage) if File.exist?(stage)
      end
    end
  end
end
