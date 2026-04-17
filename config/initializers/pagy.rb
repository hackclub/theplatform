require "pagy"

Pagy::OPTIONS[:limit] = 10

ActiveSupport.on_load(:action_controller_base) { include Pagy::Method }
