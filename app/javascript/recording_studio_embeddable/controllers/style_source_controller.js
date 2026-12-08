import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["choice", "colours", "sourceNote"]

  connect() {
    this.toggle()
  }

  toggle() {
    const custom = this.choiceValue() === "custom"
    this.coloursTargets.forEach((element) => { element.hidden = !custom })
    if (this.hasSourceNoteTarget) this.sourceNoteTarget.hidden = custom
  }

  choiceValue() {
    return this.hasChoiceTarget ? this.choiceTarget.value : "custom"
  }
}
