# Bearer tokens are now looked up by their SHA-256 digest, so the database no
# longer needs the plain token. Existing keys get their digest backfilled here
# so every consuming app keeps working with the token it already holds.
# The plain column becomes nullable and is no longer read or written; a later
# migration drops it once this release is live (old machines still read it
# during a rolling deploy).
class AddTokenDigestToApiKeys < ActiveRecord::Migration[8.1]
  def up
    add_column :api_keys, :token_digest, :string
    add_index :api_keys, :token_digest, unique: true

    # connection.execute keeps digests out of the migration log.
    connection.select_rows("SELECT id, token FROM api_keys WHERE token IS NOT NULL").each do |id, token|
      connection.execute <<~SQL.squish
        UPDATE api_keys SET token_digest = #{quote(Digest::SHA256.hexdigest(token))} WHERE id = #{quote(id)}
      SQL
    end

    change_column_null :api_keys, :token_digest, false
    change_column_null :api_keys, :token, true
  end

  def down
    change_column_null :api_keys, :token, false
    remove_index :api_keys, :token_digest
    remove_column :api_keys, :token_digest
  end

  private

  def quote(value)
    connection.quote(value)
  end
end
