# ApiKey#webhook_secret is now an Active Record encrypted attribute. Secrets
# must be read back to sign callbacks, so they are encrypted, not hashed.
# This rewrites existing plain values as ciphertext; rows already encrypted
# are left alone, so the migration is safe to re-run. It needs the
# ACTIVE_RECORD_ENCRYPTION_* keys and fails (stopping the release) without them.
class EncryptApiKeyWebhookSecrets < ActiveRecord::Migration[8.1]
  class MigrationApiKey < ActiveRecord::Base
    self.table_name = "api_keys"
    encrypts :webhook_secret
  end

  def up
    each_secret do |id, value|
      next if value.blank? || encryptor.encrypted?(value)

      store(id, MigrationApiKey.type_for_attribute(:webhook_secret).serialize(value))
    end
  end

  def down
    each_secret do |id, value|
      next unless encryptor.encrypted?(value)

      store(id, encryptor.decrypt(value))
    end
  end

  private

  def each_secret(&block)
    connection.select_rows("SELECT id, webhook_secret FROM api_keys").each(&block)
  end

  # connection.execute keeps secret values out of the migration log.
  def store(id, value)
    connection.execute "UPDATE api_keys SET webhook_secret = #{connection.quote(value)} WHERE id = #{connection.quote(id)}"
  end

  def encryptor
    ActiveRecord::Encryption.encryptor
  end
end
