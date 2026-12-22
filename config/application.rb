require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

require_relative "../lib/core_ext/warning"
# require_relative "../lib/middlewares/jp_only"
require_relative "../lib/middlewares/maintenance_mode"
require_relative "../lib/middlewares/uploads_security_headers"

module Gitfab2
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.time_zone = 'Tokyo'
    config.active_job.queue_adapter = :delayed_job
    config.action_dispatch.cookies_serializer = :hybrid

    # config.middleware.insert 0, Middlewares::JpOnly
    config.middleware.insert 0, Middlewares::MaintenanceMode
    config.middleware.insert 1, Middlewares::UploadsSecurityHeaders
  end
end
