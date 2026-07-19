require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "accepts an IANA timezone" do
    user = User.new(email_address: "valid@example.com", password: "long-password-123", timezone: "America/New_York")
    assert user.valid?
  end

  test "rejects an invalid timezone" do
    user = User.new(email_address: "invalid-zone@example.com", password: "long-password-123", timezone: "Moon/Sea_of_Tranquility")
    assert_not user.valid?
    assert user.errors[:timezone].any?
  end

  test "requires a sufficiently long password" do
    user = User.new(email_address: "short-password@example.com", password: "short", timezone: "UTC")
    assert_not user.valid?
    assert user.errors[:password].any?
  end
end
