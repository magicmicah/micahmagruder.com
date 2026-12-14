require "test_helper"

class PostVisibilityTest < ActionDispatch::IntegrationTest
  setup do
    @public_post = posts(:one)
    @hidden_post = posts(:two)
  end

  test "anonymous readers can only view public posts" do
    assert_post_available @public_post

    each_post_url(@hidden_post) do |url|
      get url
      assert_response :not_found
      assert_not_includes response.body, @hidden_post.title
    end
  end

  test "signed-in owner can preview hidden posts and read public posts" do
    post session_url, params: { email_address: users(:one).email_address, password: "password" }
    assert_redirected_to root_url

    assert_post_available @hidden_post
    assert_post_available @public_post
  end

  test "anonymous index, search and tag results only list public posts" do
    tag = tags(:one)
    @hidden_post.tags << tag

    [ posts_url, posts_url(query: "Title"), tag_url(tag.name) ].each do |url|
      get url
      assert_response :success
      assert_select ".post-title", text: @public_post.title
      assert_select ".post-title", text: @hidden_post.title, count: 0
    end
  end

  private
    def each_post_url(post)
      [ post.id, post.to_param ].each do |identifier|
        yield post_url(identifier)
        yield post_url(identifier, format: :json)
      end
    end

    def assert_post_available(post)
      each_post_url(post) do |url|
        get url
        assert_response :ok
        if url.end_with?(".json")
          assert_equal post.id, response.parsed_body.fetch("id")
        else
          assert_select ".post-title", text: post.title
        end
      end
    end
end
