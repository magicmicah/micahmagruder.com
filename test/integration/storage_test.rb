require "test_helper"

class StorageTest < ActionDispatch::IntegrationTest
  PNG = Base64.strict_decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")

  teardown do
    @blob&.delete
  end

  test "both upload steps require a session" do
    assert_no_difference "ActiveStorage::Blob.count" do
      initiate
      assert_response :unauthorized
    end

    sign_in
    start_upload
    delete session_path
    transfer PNG
    assert_response :unauthorized
    assert_not @blob.service.exist?(@blob.key)
  end

  test "declarations are limited before allocating a blob" do
    sign_in
    assert_no_difference "ActiveStorage::Blob.count" do
      [ { byte_size: 0 }, { byte_size: 10.megabytes + 1 }, { content_type: "text/html" } ].each do |attributes|
        initiate(**attributes)
        assert_response :unprocessable_content
      end
    end
  end

  test "check bytes independently of declaration and checksum" do
    sign_in
    bytes = "x" * PNG.bytesize
    start_upload(checksum: Digest::MD5.base64digest(bytes))
    transfer bytes
    assert_response :unprocessable_content
    assert_not @blob.service.exist?(@blob.key)
    transfer PNG
    assert_response :unprocessable_content
    assert_not @blob.service.exist?(@blob.key)
  end

  test "short uploads fail and client analysis flags are ignored" do
    sign_in
    start_upload(metadata: { analyzed: true, identified: true })
    assert_not @blob.analyzed?
    assert_not @blob.identified?
    transfer PNG.byteslice(0, 32)
    assert_response :unprocessable_content
    assert_not @blob.service.exist?(@blob.key)
    assert_not EditorUpload.valid_body?(StringIO.new(PNG + "extra"), @blob)
  end

  test "editor upload and draft downloads including disk redirect and shared public embed" do
    sign_in
    start_upload
    transfer PNG
    assert_response :no_content
    assert_equal PNG, @blob.download
    posts(:two).update!(body: ActionText::Attachment.from_attachable(@blob).to_html)
    get rails_blob_path(@blob)
    assert_response :redirect
    disk_url = response.location
    get disk_url
    assert_response :success

    delete session_path
    [ disk_url, rails_blob_path(@blob), rails_storage_proxy_path(@blob),
      rails_representation_path(@blob.variant(resize_to_limit: [ 8, 8 ])) ].each do |url|
      get url
      assert_response :not_found
    end

    posts(:one).update!(body: ActionText::Attachment.from_attachable(@blob).to_html)
    get rails_blob_path(@blob)
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal PNG, response.body

    get rails_storage_proxy_path(@blob)
    assert_equal PNG, response.body
    variant = @blob.variant(resize_to_limit: [ 8, 8 ])
    get rails_representation_path(variant)
    assert_response :redirect
    variant_url = response.location
    get variant_url
    assert_response :success
    posts(:one).update!(visible: false)
    get variant_url
    assert_response :not_found
  ensure
    variant&.image&.blob&.delete
  end

  test "cleanup rechecks stale candidates and retries committed deletions" do
    sign_in
    start_upload
    transfer PNG
    PendingStorageDeletion.sweep
    assert @blob.reload
    @blob.update_column(:created_at, 8.days.ago)
    Page.create!(slug: "test-page", title: "Test", content: ActionText::Attachment.from_attachable(@blob).to_html)
    PendingStorageDeletion.claim(@blob.id, 7.days.ago)
    assert_equal PNG, @blob.reload.download
    delete session_path
    get rails_blob_path(@blob)
    assert_response :redirect

    sign_in
    previous = @blob
    start_upload
    transfer PNG
    @blob.update_column(:created_at, 8.days.ago)
    PendingStorageDeletion.claim(@blob.id, 7.days.ago)
    assert_not ActiveStorage::Blob.exists?(@blob.id)
    assert @blob.service.exist?(@blob.key)
    PendingStorageDeletion.sweep
    assert_not @blob.service.exist?(@blob.key)
    assert_empty PendingStorageDeletion.all
    assert_equal PNG, previous.reload.download
  ensure
    previous&.delete
  end

  private
    def sign_in
      post session_path, params: { email_address: users(:one).email_address, password: "password" }
    end

    def initiate(**attributes)
      blob = { filename: "pixel.png", byte_size: PNG.bytesize, content_type: "image/png",
               checksum: Digest::MD5.base64digest(PNG) }
      post rails_direct_uploads_path, params: { blob: blob.merge(attributes) }, as: :json
    end

    def start_upload(**attributes)
      initiate(**attributes)
      assert_response :success
      @blob = ActiveStorage::Blob.find_signed!(response.parsed_body.fetch("signed_id"))
      @upload = response.parsed_body.fetch("direct_upload")
    end

    def transfer(bytes)
      put @upload.fetch("url"), params: bytes, headers: @upload.fetch("headers")
    end
end
