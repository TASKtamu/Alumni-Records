import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["row", "destination", "newField", "notApplicable"]

  connect() {
    this.destinationTargets.forEach(destination => this.updateRow(destination))
  }

  update(event) {
    this.updateRow(event.currentTarget)
  }

  updateRow(destination) {
    const row = destination.closest("tr")
    const newField = this.newFieldTargets.find(target => target.closest("tr") === row)
    const notApplicable = this.notApplicableTargets.find(target => target.closest("tr") === row)
    const addingField = destination.value === "new"

    row.classList.toggle("import-mapping-row--new", addingField)
    newField.hidden = !addingField
    notApplicable.hidden = addingField
  }
}
