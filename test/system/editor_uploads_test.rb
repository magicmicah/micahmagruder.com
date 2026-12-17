require "application_system_test_case"

class EditorUploadsTest < ApplicationSystemTestCase
  test "Trix uploads a local image and saves a signed embed" do
    visit new_session_path
    fill_in "email_address", with: users(:one).email_address
    fill_in "password", with: "password"
    click_button "Sign in"
    assert_current_path root_path

    visit new_post_path
    fill_in "Title", with: "Pixel upload"
    assert_selector "trix-editor[contenteditable]"
    page.execute_script(<<~JS)
      const data = atob("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")
      const bytes = Uint8Array.from(data, c => c.charCodeAt(0))
      document.querySelector("trix-editor").editor.insertFile(new File([bytes], "pixel.png", { type: "image/png" }))
    JS
    assert_selector "trix-editor figure[data-trix-attachment*='sgid']", wait: 10
    click_button "Create post"
    assert_selector "main img[src*='representations']"
    blob = Post.find_by!(title: "Pixel upload").body.embeds.blobs.sole
    assert_equal "pixel.png", blob.filename.to_s
  ensure
    blob&.variant_records&.each { |variant| variant.image.blob.delete }
    blob&.delete
  end
end
