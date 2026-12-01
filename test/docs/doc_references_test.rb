require "test_helper"

# 文書が指している物が、名前を変えたり消したりしたあとも残っているかを確かめる。
# 書かれた内容がコードと合っているかまでは見ない（doc/README.md の「文書とコードの照らし合わせ」）
class DocReferencesTest < ActiveSupport::TestCase
  DOCUMENTS = ["CLAUDE.md", "docker/README.md", *Dir["doc/*.md", base: Rails.root]].sort.freeze
  # バッククォートの中の、リポジトリ直下のディレクトリから始まるもの。`bin/rails test` は先頭の語だけを見る
  PATH = %r{`((?:app|bin|config|db|doc|docker|lib|public|test|\.claude|\.github)/[^`\s#]*)}
  HEADING_REFERENCE = /`(doc\/[\w.]+\.md)` の「([^」]+)」/

  test "文書が指すファイルとディレクトリがある" do
    missing = DOCUMENTS.flat_map do |document|
      read(document).scan(PATH).flatten.uniq.reject { |path| path.include?("<") }.filter_map do |path|
        found = path.include?("*") ? Dir.glob(path, base: Rails.root).any? : Rails.root.join(path).exist?
        "#{document}: #{path}" unless found
      end
    end

    assert_empty missing, "文書が指している物がありません。名前を変えたなら文書も直してください"
  end

  test "文書が参照する見出しがある" do
    missing = DOCUMENTS.flat_map do |document|
      read(document).scan(HEADING_REFERENCE).uniq.filter_map do |target, heading|
        path = Rails.root.join(target)
        # 「CSS (Tailwind CSS)」のような括弧の補足は、参照では省いてよい
        headings = path.exist? ? read(target).scan(/^#+ (.+)$/).flatten.flat_map { [it.strip, it.sub(/\s*\(.*\)\z/, "")] } : []
        "#{document}: #{target} の「#{heading}」" unless headings.include?(heading)
      end
    end

    assert_empty missing, "参照している見出しがありません。見出しを変えたなら参照する側も直してください"
  end

  private

  def read(document)
    Rails.root.join(document).read
  end
end
