# Idempotent: creates the admin account (there is no sign-up). The password is never stored in
# the repo; pass it once with ADMIN_PASSWORD=... bin/rails db:seed. Running again with
# ADMIN_PASSWORD changes the password; without it, an existing admin is left untouched.
admin = User.find_or_initialize_by(username: "admin")
password = ENV["ADMIN_PASSWORD"].presence
abort "Set ADMIN_PASSWORD to create the admin account." if admin.new_record? && password.nil?
admin.password = password if password
admin.admin = true
admin.save!
puts "Admin account ready (username: admin)."
