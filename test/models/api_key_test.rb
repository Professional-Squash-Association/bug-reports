require "test_helper"

# Covers how API key secrets are stored: the bearer token only as a SHA-256
# digest, the webhook secret encrypted but readable for signing.
class ApiKeyTest < ActiveSupport::TestCase
  test "a new key exposes its token once and stores only the digest" do
    key = ApiKey.create!(name: "myapp", github_repo: "example-org/myapp")

    assert_match(/\A\h{64}\z/, key.token)
    assert_equal Digest::SHA256.hexdigest(key.token), key.token_digest
    assert_nil ApiKey.find(key.id).token
    assert_nil ApiKey.connection.select_value("SELECT token FROM api_keys WHERE id = #{key.id}")
  end

  test "authenticate finds a key by its token" do
    assert_equal api_keys(:secure), ApiKey.authenticate("test_token_secure")
    assert_nil ApiKey.authenticate("wrong")
    assert_nil ApiKey.authenticate("")
    assert_nil ApiKey.authenticate(nil)
  end

  test "the webhook secret is encrypted at rest and readable for signing" do
    key = ApiKey.create!(name: "myapp", github_repo: "example-org/myapp")
    stored = ApiKey.connection.select_value("SELECT webhook_secret FROM api_keys WHERE id = #{key.id}")

    assert ActiveRecord::Encryption.encryptor.encrypted?(stored)
    assert_not_includes stored, key.webhook_secret
    assert_match(/\A\h{64}\z/, ApiKey.find(key.id).webhook_secret)
  end
end
