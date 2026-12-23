source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.2"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.6"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

gem "propshaft"

# JavaScript / CSS は Vite でビルドする [https://vite-ruby.netlify.app/]
gem "vite_rails"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# アバターの画像を libvips で切り抜いて縮める。libvips は docker/Dockerfile で入れる。
# 読み込むと libvips を探すので、使う所（AvatarImage）で require する
gem "ruby-vips", "~> 2.3", require: false

# 課題の本文の Markdown（GFM）を HTML にする。Rust の comrak を使うので、ビルド済みの gem が入る
gem "commonmarker", "~> 3.1"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# gem 'rubyzip'

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Formatter
  gem 'rubocop-shopify'
end

group :development do
  # 開発環境で送ったメールを、送らずに /letter_opener で見る
  gem "letter_opener_web", "~> 3.0"
end

group :test do
  # Code coverage analysis with branch/condition coverage
  gem "simplecov", require: false
end
