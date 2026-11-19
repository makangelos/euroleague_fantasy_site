# Serves the single-page app shell; data comes from /api/players.
class PagesController < ApplicationController
  allow_unauthenticated_access
end
