import { Controller } from "@hotwired/stimulus"

// T5-25: Collapses the alumnus sidebar. Clearing src as well as the contents
// lets the same record be selected again, which reloads its saved notes.
export default class extends Controller {
  close() {
    const frame = this.element.closest("turbo-frame")
    frame.removeAttribute("src")
    frame.replaceChildren()
  }
}
