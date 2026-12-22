require "test_helper"

class LinkValidationTest < ActionDispatch::IntegrationTest
  test "browser creates validate the URL" do
    sign_in
    assert_create_validation
  end

  test "API token creates validate the URL" do
    users(:one).generate_api_token!
    assert_create_validation(as: :json, headers: { "Authorization" => "Bearer #{users(:one).api_token}" })
  end

  test "browser updates validate the URL" do
    sign_in
    assert_update_validation
  end

  test "JSON updates validate the URL" do
    sign_in
    assert_update_validation(as: :json)
  end

  private

  def sign_in
    post session_url, params: { email_address: users(:one).email_address, password: "password" }
    assert_redirected_to root_url
  end

  def invalid_urls
    [ "prefix https://example.org/", "ftp://example.org/", "https://bad_host.example/",
      "https://example.org/#part\n" ]
  end

  def assert_create_validation(**options)
    invalid_urls.each do |url|
      assert_no_difference("Link.count") do
        post links_url, params: { link: { title: "Example", url: url } }, **options
      end
      assert_response :unprocessable_entity
      assert_includes response.body, "must be a valid HTTP or HTTPS URL"
    end

    assert_difference("Link.count", 1) do
      post links_url, params: { link: { title: "Example", url: "https://example.org/path?q=1#part" } }, **options
    end
    assert_response(options[:as] == :json ? :created : :redirect)
    assert_equal "https://example.org/path?q=1#part", Link.order(:id).last.url
  end

  def assert_update_validation(**options)
    link = Link.create!(title: "Example", url: "https://example.org/original")
    invalid_urls.each do |url|
      patch link_url(link), params: { link: { url: url } }, **options
      assert_response :unprocessable_entity
      assert_includes response.body, "must be a valid HTTP or HTTPS URL"
      assert_equal "https://example.org/original", link.reload.url
    end

    patch link_url(link), params: { link: { url: "http://example.org/updated" } }, **options
    assert_response(options[:as] == :json ? :ok : :redirect)
    assert_equal "http://example.org/updated", link.reload.url
  end
end
