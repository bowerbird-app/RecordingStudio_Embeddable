import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["choice", "customControls"]
  static values = { editable: true }

  connect() {
    this.toggle()
  }

  toggle() {
    const custom = this.choiceValue() === "custom"
    this.customControlsTargets.forEach((element) => {
      element.hidden = !custom
      if (!this.editableValue) return

      element.querySelectorAll("input, select, textarea, button").forEach((field) => {
        field.disabled = !custom
      })
    })
  }

  choiceValue() {
    return this.hasChoiceTarget ? this.choiceTarget.value : "custom"
  }
}
