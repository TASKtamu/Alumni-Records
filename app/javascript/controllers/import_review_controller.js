import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["choices", "summary", "pending", "confirm", "rowChoice", "missingAction", "comparisonNote"]

  connect() {
    this.reviewedChoices = this.choiceValues(true)
    this.restoreChoices()
  }

  choicesChanged(event) {
    if (event.target.form === this.choicesTarget) this.restoreChoices()
  }

  restoreChoices() {
    if (!this.reviewedChoices) return

    const changed = this.choiceValues(false) !== this.reviewedChoices
    this.pendingTarget.hidden = !changed
    this.summaryTarget.classList.toggle("import-summary--pending", changed)
    if (this.hasConfirmTarget) this.confirmTarget.disabled = changed
    this.comparisonNoteTargets.forEach(note => {
      note.textContent = changed
        ? "Choices changed. Update preview to see the new result."
        : "After import is based on your last updated preview."
    })

    const group = this.choicesTarget.querySelector('input[name="decisions[duplicates]"]:checked')
    if (group) {
      this.rowChoiceTargets.forEach(select => {
        select.options[0].textContent = `${group.dataset.choiceLabel} (group choice)`
      })
    }
    const withoutEmail = this.choicesTarget.querySelector('input[name="decisions[without_email]"]')
    this.missingActionTargets.forEach(label => {
      label.textContent = withoutEmail?.checked ? "Add as new" : "Don't add"
    })
  }

  choiceValues(defaults) {
    return JSON.stringify([...this.choicesTarget.elements]
      .filter(input => input.name.startsWith("decisions["))
      .map(input => {
        if (input.type === "checkbox" || input.type === "radio") {
          return [input.name, input.value, defaults ? input.defaultChecked : input.checked]
        }
        const value = defaults
          ? ([...input.options].find(option => option.defaultSelected) || input.options[0]).value
          : input.value
        return [input.name, value]
      }))
  }
}
