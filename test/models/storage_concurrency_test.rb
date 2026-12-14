require "test_helper"

class StorageConcurrencyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @bytes = "%PDF-1.4\n%%EOF\n".b
    @blob = ActiveStorage::Blob.create_before_direct_upload!(filename: "test.pdf", content_type: "application/pdf",
      byte_size: @bytes.bytesize, checksum: Digest::MD5.base64digest(@bytes))
    @blob.update_column(:created_at, 8.days.ago)
  end

  teardown do
    @page&.destroy!
    @blob.purge
  end

  test "a committed attachment wins against cleanup waiting on the blob" do
    EditorUpload.publish!(@blob, StringIO.new(@bytes))
    @page = Page.create!(title: "Race", slug: "race")
    @blob.with_lock do
      @page.update!(content: ActionText::Attachment.from_attachable(@blob).to_html)
      @worker = competing_write { PendingStorageDeletion.claim(@blob.id, 7.days.ago) }
    end
    @worker.value
    assert @blob.reload.attachments.exists?
    assert_not PendingStorageDeletion.exists?(key: @blob.key)
  end

  test "concurrent valid retries publish only complete files" do
    @blob.with_lock do
      @worker = competing_write { EditorUpload.publish!(ActiveStorage::Blob.find(@blob.id), StringIO.new(@bytes)) }
      EditorUpload.publish!(@blob, StringIO.new(@bytes))
      assert_equal @bytes, @blob.download
    end
    @worker.value
    assert_equal @bytes, @blob.download
  end

  private
    def competing_write(&operation)
      ready = Queue.new
      thread = Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          ready << connection.raw_connection.backend_pid
          operation.call
        end
      end

      Timeout.timeout(5) do
        pid = ready.pop
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          until ActiveRecord::Base.uncached { connection.select_value("SELECT pg_backend_pid() = ANY(pg_blocking_pids(#{Integer(pid)}))") }
            thread.value unless thread.alive?
            sleep 0.01
          end
        end
      end
      thread
    end
end
