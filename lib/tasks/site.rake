namespace :site do
  desc "Write the static site to DIR (default: dist): the page, players.json, public/ and the compiled assets"
  task build: :environment do
    abort "Run bin/rails assets:precompile first." unless Rails.public_path.join("assets/.manifest.json").exist?

    out = Pathname(ENV.fetch("DIR", Rails.root.join("dist").to_s))
    FileUtils.rm_rf(out)
    FileUtils.mkdir_p(out)
    FileUtils.cp_r(Rails.public_path.children, out)
    out.join("index.html").write(PagesController.render(:index))
    out.join("players.json").write(PlayerTable.new.to_json)
    # Cloudflare Pages response headers: digest-stamped assets never change; the data does.
    out.join("_headers").write(<<~HEADERS)
      /assets/*
        Cache-Control: public, max-age=31536000, immutable
      /players.json
        Cache-Control: no-cache
    HEADERS
    puts "Static site written to #{out}"
  end
end
