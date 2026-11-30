ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)
# bin/rails test で運営者画面のテスト（test/ops）を流さない。別のロールとルートで動かすので bin/rails test:ops で流す。
# Rails のテストの実行がファイルを集めるときに読む。パスを指定して流すときは効かない
ENV["DEFAULT_TEST_EXCLUDE"] ||= "test/{system,dummy,fixtures,ops}/**/*_test.rb"

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.
