require "test_helper"

class ProfileEmailConfirmationTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    post session_path, params: { email_address: @user.email_address, password: "password" }
    assert_response :redirect
  end

  test "email change without current password is rejected" do
    original_email = @user.email_address
    patch profile_path, params: { user: { email_address: "new@example.com" } }
    assert_response :unprocessable_entity
    assert_equal original_email, @user.reload.email_address
  end

  test "email change with an incorrect current password is rejected" do
    original_email = @user.email_address
    patch profile_path, params: { user: { email_address: "new@example.com" }, current_password: "incorrect" }
    assert_response :unprocessable_entity
    assert_equal original_email, @user.reload.email_address
    assert_select "[role=alert]", /Current password/
  end

  test "email change with the correct current password succeeds" do
    patch profile_path, params: { user: { email_address: "new@example.com" }, current_password: "password" }
    assert_redirected_to profile_path
    assert_equal "new@example.com", @user.reload.email_address
  end

  test "unchanged normalized email requires no current password" do
    original_email = @user.email_address
    patch profile_path, params: { user: { email_address: "  #{original_email.upcase}  " } }
    assert_redirected_to profile_path
    assert_equal original_email, @user.reload.email_address
  end

  test "request without an email parameter requires no current password" do
    original_email = @user.email_address
    patch profile_path, params: { user: { unrelated_field: "unchanged" } }
    assert_redirected_to profile_path
    assert_equal original_email, @user.reload.email_address
  end

  test "profile form has a password field that is not populated" do
    get profile_path
    assert_response :success
    assert_select "label[for=email_current_password]"
    assert_select "input[type=password][name=current_password][id=email_current_password]" do |inputs|
      assert_not inputs.first.key?("value") && inputs.first["value"].present?
    end
  end
end
