require "test_helper"

# RLS が「効いているつもりで実は素通り」になっていないことを確認する。
# ここが落ちている状態では RowLevelSecurityTest が通っても意味がない。
class RlsConfigurationTest < ActiveSupport::TestCase
  test "接続ロールは RLS をバイパスしない" do
    role = ApplicationRecord.with_connection do |connection|
      connection.select_one(<<~SQL)
        SELECT rolsuper, rolbypassrls FROM pg_roles WHERE rolname = current_user
      SQL
    end

    assert_equal false, role["rolsuper"], "接続ロールがスーパーユーザです。RLS は適用されません"
    assert_equal false, role["rolbypassrls"], "接続ロールが BYPASSRLS を持っています"
  end

  test "operators は利用テナント側のロールから参照できない" do
    rls, roles = ApplicationRecord.with_connection do |connection|
      [
        connection.select_value("SELECT relrowsecurity FROM pg_class WHERE relname = 'operators'"),
        connection.select_values(
          "SELECT unnest(roles)::text FROM pg_policies WHERE tablename = 'operators'",
        ),
      ]
    end

    assert_equal true, rls, "operators の RLS が無効になっている"
    assert_not_includes roles, ENV.fetch("DB_USER", "appstdio_app"),
      "利用テナント側のロール向けのポリシーがあると、運営者のパスワードハッシュが参照できてしまう"
    assert_not_includes roles, "public"
    assert_equal false, ApplicationRecord.with_connection { |c|
      c.select_value("SELECT relforcerowsecurity FROM pg_class WHERE relname = 'operators'")
    }, "FORCE を付けると所有者にも RLS が適用され、運営者画面から参照できなくなる"
  end

  test "接続ロールはテーブルの所有者ではない" do
    owned = ApplicationRecord.with_connection do |connection|
      connection.select_values(<<~SQL)
        SELECT tablename FROM pg_tables
         WHERE schemaname = 'public' AND tableowner = current_user
      SQL
    end

    assert_empty owned,
      "接続ロールが所有しているテーブルには RLS が適用されません: #{owned.join(", ")}"
  end

  test "ポリシーの適用先が public のままになっていない" do
    policies = ApplicationRecord.with_connection do |connection|
      connection.select_values(<<~SQL)
        SELECT tablename || '.' || policyname
          FROM pg_policies
         WHERE schemaname = 'public' AND 'public' = ANY(roles)
         ORDER BY 1
      SQL
    end

    assert_empty policies,
      "ポリシーは permissive (OR 結合) なので、PUBLIC 宛だと後から追加した" \
      "テナント束縛ロールにも適用され、束縛が効かなくなります: #{policies.join(", ")}"
  end

  test "書き込みのポリシーには WITH CHECK が付いている" do
    policies = ApplicationRecord.with_connection do |connection|
      connection.select_values(<<~SQL)
        SELECT tablename || '.' || policyname
          FROM pg_policies
         WHERE schemaname = 'public' AND cmd IN ('INSERT', 'UPDATE', 'ALL') AND with_check IS NULL
         ORDER BY 1
      SQL
    end

    assert_empty policies,
      "WITH CHECK が無いと、書き込む行の tenant_id を確かめず、他のテナントの行を作れてしまいます: #{policies.join(", ")}"
  end

  test "tenant_id を持つテーブルは必ず RLS が有効になっている" do
    unprotected = ApplicationRecord.with_connection do |connection|
      connection.select_values(<<~SQL)
        SELECT c.relname
          FROM pg_class c
          JOIN pg_namespace n ON n.oid = c.relnamespace
          JOIN pg_attribute a ON a.attrelid = c.oid
         WHERE n.nspname = 'public'
           AND c.relkind = 'r'
           AND a.attname = 'tenant_id'
           AND a.attnum > 0
           AND NOT a.attisdropped
           AND NOT c.relrowsecurity
         ORDER BY c.relname
      SQL
    end

    assert_empty unprotected,
      "RLS が有効になっていないテナントスコープのテーブルがあります: #{unprotected.join(", ")}"
  end

  test "own_memberships は所有者の権限で動き、検索パスを固定している" do
    function = ApplicationRecord.with_connection do |connection|
      connection.select_one(<<~SQL)
        SELECT p.prosecdef, p.proconfig, pg_get_userbyid(p.proowner) AS owner
          FROM pg_proc p WHERE p.proname = 'own_memberships'
      SQL
    end

    assert_equal true, function["prosecdef"], "SECURITY DEFINER でないと、tenant_users の RLS で今のテナントの行しか返さない"
    assert_not_equal ENV.fetch("DB_USER", "appstdio_app"), function["owner"], "接続ロールの持ち物だと RLS を通る"
    assert_match(/search_path/, function["proconfig"].to_s, "SECURITY DEFINER の関数は search_path を固定しないと乗っ取られうる")
  end
end
