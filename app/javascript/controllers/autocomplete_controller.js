import { Controller } from "@hotwired/stimulus"

// T5-7: Type-ahead filter for the company/role fields. Typing narrows a list
// of existing values pulled from the database; Tab (or Enter) accepts the
// highlighted match, the way shell/path autocomplete works.
export default class extends Controller {
  static targets = ["input", "list"]
  static values = { options: Array }

  connect() {
    this.matches = []
    this.activeIndex = -1
  }

  filter() {
    const query = this.inputTarget.value.trim().toLowerCase()

    if (!query) {
      this.close()
      return
    }

    const startsWith = this.optionsValue.filter((option) =>
      option.toLowerCase().startsWith(query)
    )
    const contains = this.optionsValue.filter(
      (option) =>
        !option.toLowerCase().startsWith(query) &&
        option.toLowerCase().includes(query)
    )

    this.matches = [...startsWith, ...contains].slice(0, 8)

    if (this.matches.length === 0) {
      this.close()
      return
    }

    this.activeIndex = 0
    this.render()
  }

  keydown(event) {
    if (this.listTarget.hidden) return

    switch (event.key) {
      case "Tab":
      case "Enter":
        if (this.activeIndex >= 0) {
          event.preventDefault()
          this.choose(this.matches[this.activeIndex])
        }
        break
      case "ArrowDown":
        event.preventDefault()
        this.move(1)
        break
      case "ArrowUp":
        event.preventDefault()
        this.move(-1)
        break
      case "Escape":
        this.close()
        break
    }
  }

  move(step) {
    const count = this.matches.length
    this.activeIndex = (this.activeIndex + step + count) % count
    this.render()
  }

  choose(value) {
    this.inputTarget.value = value
    this.close()
  }

  blur() {
    // Give a mousedown on a suggestion a chance to register before closing.
    setTimeout(() => this.close(), 100)
  }

  close() {
    this.matches = []
    this.activeIndex = -1
    this.listTarget.hidden = true
    this.listTarget.innerHTML = ""
  }

  render() {
    this.listTarget.innerHTML = this.matches
      .map((option, index) => {
        const li = document.createElement("li")
        li.textContent = option
        li.dataset.index = index
        if (index === this.activeIndex) li.classList.add("active")
        return li.outerHTML
      })
      .join("")
    this.listTarget.hidden = false

    this.listTarget.querySelectorAll("li").forEach((li) => {
      li.addEventListener("mousedown", (event) => {
        event.preventDefault()
        this.choose(this.matches[Number(li.dataset.index)])
      })
    })
  }
}
