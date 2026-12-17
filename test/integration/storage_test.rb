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

  test "cleared and stale embeds do not authorize access and current bodies survive missing rows" do
    sign_in
    start_upload
    transfer PNG
    delete session_path
    html = ActionText::Attachment.from_attachable(@blob).to_html
    posts(:two).update!(body: html)
    published = posts(:one)
    published.update!(body: html)
    published.update!(body: "")
    assert_empty published.reload.body.embeds
    get rails_blob_path(@blob)
    assert_response :not_found

    published.update!(body: html)
    published.body.update_column(:body, "<div>Edited</div>")
    assert published.reload.body.embeds.attached?
    get rails_storage_proxy_path(@blob)
    assert_response :not_found

    published.body.update_columns(body: "", updated_at: 8.days.ago)
    PendingStorageDeletion.sweep
    assert_empty published.reload.body.embeds
    assert_equal PNG, @blob.reload.download

    published.body.update_column(:body, html)
    ActiveStorage::Attachment.where(blob_id: @blob.id).delete_all
    get rails_blob_path(@blob)
    assert_response :redirect
    @blob.update_column(:created_at, 8.days.ago)
    PendingStorageDeletion.sweep
    assert_equal PNG, @blob.reload.download
  end

  test "standalone links are inventoried without leaking URLs or authorizing downloads" do
    sign_in
    start_upload
    transfer PNG
    delete session_path
    url = rails_blob_url(@blob)
    posts(:one).update!(body: %(<a href="#{url}">File</a>))
    posts(:two).update!(body: ActionText::Attachment.from_attachable(@blob, url: url).to_html)
    page = Page.create!(title: "Legacy", slug: "legacy", content_html: %(<img src="#{rails_storage_proxy_path(@blob)}">))
    link = Link.create!(title: "Original", url: url)
    assert_no_difference "ActiveStorage::Attachment.count" do
      assert_equal [ "Post##{posts(:one).id}.body", "Page##{page.id}.content_html", "Link##{link.id}.url" ].sort,
        LegacyAttachmentInventory.each.to_a.sort
    end
    get url
    assert_response :not_found
  end

  test "a staged transfer repairs partial files and refuses corrupt retries" do
    sign_in
    start_upload
    path = @blob.service.path_for(@blob.key)
    FileUtils.mkdir_p(File.dirname(path))
    File.binwrite(path, "partial")
    File.binwrite("#{path}.upload", "interrupted")
    transfer PNG
    assert_response :no_content
    assert_equal PNG, @blob.download
    assert_not File.exist?("#{path}.upload")

    transfer PNG.byteslice(0...-1) + "x"
    assert_response :unprocessable_content
    assert_equal PNG, @blob.download
    transfer PNG
    assert_response :no_content
  end

  test "interrupted streaming leaves no published or staging file" do
    sign_in
    start_upload
    input = StringIO.new(PNG)
    def input.readpartial(*)
      raise IOError, "interrupted"
    end

    assert_raises(IOError) { EditorUpload.publish!(@blob, input) }
    assert_not @blob.service.exist?(@blob.key)
    assert_not @blob.service.exist?("#{@blob.key}.upload")
    transfer PNG
    assert_response :no_content
  end

  test "failed variant removal keeps durable work for a later sweep" do
    sign_in
    start_upload
    transfer PNG
    @blob.update_column(:created_at, 8.days.ago)
    variant = @blob.variant(resize_to_limit: [ 8, 8 ]).processed.image.blob
    directory = @blob.service.path_for("variants/#{@blob.key}/")
    FileUtils.mkdir_p(directory)
    File.binwrite(File.join(directory, "preview"), PNG)
    PendingStorageDeletion.claim(@blob.id, 7.days.ago)
    assert_empty variant.reload.attachments
    pending = PendingStorageDeletion.find_by!(key: @blob.key)
    def pending.remove_variants!(_directory)
      raise Errno::EACCES
    end

    assert_raises(Errno::EACCES) { pending.remove_files! }
    assert_not @blob.service.exist?(@blob.key)
    assert PendingStorageDeletion.exists?(pending.id)
    assert File.directory?(directory)
    variant.update_column(:created_at, 8.days.ago)
    PendingStorageDeletion.sweep
    assert_not File.exist?(directory)
    assert_not variant.service.exist?(variant.key)
    assert_empty PendingStorageDeletion.all
  ensure
    variant&.delete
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
