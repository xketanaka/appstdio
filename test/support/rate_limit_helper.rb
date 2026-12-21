module RateLimitHelper
  # テスト環境のキャッシュは null_store で、rate_limit の回数を数えない（E2E のサーバも同じ環境で、
  # 同じ IP から何度もログインするため）。ブロックの間だけ数えるようにする
  def with_rate_limit_counting
    counter = ActiveSupport::Cache::MemoryStore.new
    Rails.cache.define_singleton_method(:increment) { |name, amount = 1, **options| counter.increment(name, amount, **options) }
    yield
  ensure
    Rails.cache.singleton_class.remove_method(:increment)
  end
end
