# Bearer token authentication for applications calling this API.
# Each key identifies one consuming app: a unique API token for
# authentication, a webhook secret used to sign closure callback payloads
# sent back to the app, and the GitHub repository where the app's reports
# are filed as issues.
#
# Only the token's SHA-256 digest is stored; the plain token is available on
# the new record once, right after create, so it can be handed to the app.
# The webhook secret is needed in clear to sign callbacks, so it is encrypted
# with Active Record encryption rather than hashed.
#
# Onboard a new app with:
#   key = ApiKey.create!(name: "myapp", github_repo: "my-org/myapp")
#   key.token # => give this to the app as BUG_REPORT_API_KEY
class ApiKey < ApplicationRecord
  # The plain-text column is dropped in a follow-up migration.
  self.ignored_columns += [ "token" ]

  encrypts :webhook_secret

  attr_reader :token

  before_create :generate_secrets

  validates :name, presence: true, uniqueness: true
  validates :github_repo, presence: true, format: {
    with: %r{\A[\w.-]+/[\w.-]+\z},
    message: "must be in owner/repository form"
  }

  # The key whose token matches, or nil.
  def self.authenticate(token)
    find_by(token_digest: digest(token)) if token.present?
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token)
  end

  # The GitHub repository for a source app, or nil if the source is unknown.
  def self.repo_for(source)
    find_by(name: source)&.github_repo
  end

  private

  def generate_secrets
    @token = SecureRandom.hex(32)
    self.token_digest = self.class.digest(@token)
    self.webhook_secret = SecureRandom.hex(32)
  end
end
