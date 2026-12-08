// Import and register all your controllers from the importmap via controllers/**/*_controller
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("controllers", application)

// Eager load FlatPack controllers
eagerLoadControllersFrom("controllers/flat_pack", application)

// Style tab Match / Custom toggle
eagerLoadControllersFrom("controllers/recording_studio_embeddable", application)
