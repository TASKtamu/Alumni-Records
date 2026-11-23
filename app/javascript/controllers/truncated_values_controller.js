
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.handleClick = this.handleClick.bind(this)
    this.handleKeydown = this.handleKeydown.bind(this)
    this.checkOverflow = this.checkOverflow.bind(this)

    this.element.addEventListener("click", this.handleClick)
    this.element.addEventListener("keydown", this.handleKeydown)
    window.addEventListener("resize", this.checkOverflow)

    this.createPopup()

    this.resizeObserver = new ResizeObserver(this.checkOverflow)
    this.resizeObserver.observe(this.element)

    this.checkOverflow()
  }

  disconnect() {
    this.resizeObserver.disconnect()
    window.removeEventListener("resize", this.checkOverflow)
    this.element.removeEventListener("click", this.handleClick)
    this.element.removeEventListener("keydown", this.handleKeydown)
    this.popup.remove()
  }

  checkOverflow() {
    this.element.querySelectorAll(".truncated-value").forEach((value) => {
      const cell = value.closest("td")
      const truncated = value.scrollWidth > value.clientWidth + 1

      value.classList.toggle("is-truncated", truncated)
      cell.classList.toggle("has-truncated-value", truncated)

      // Make truncated plain text keyboard accessible.
      if (value.tagName !== "A") {
        if (truncated) {
          value.setAttribute("tabindex", "0")
          value.setAttribute("role", "button")
          value.setAttribute("aria-label", `View full value: ${value.textContent.trim()}`)
        } else {
          value.removeAttribute("tabindex")
          value.removeAttribute("role")
          value.removeAttribute("aria-label")
        }
      }

      // Add an expand button only when the text is cut off.
      let button = cell.querySelector(".expand-value-button")

      if (truncated && !button) {
        button = document.createElement("button")
        button.type = "button"
        button.className = "expand-value-button"
        button.textContent = "⤢"
        button.setAttribute("aria-label", "View full value")
        cell.appendChild(button)
      } else if (!truncated && button) {
        button.remove()
      }
    })
  }


    handleClick(event) {
        const button = event.target.closest(".expand-value-button")

        if (button && this.element.contains(button)) {
            const value = button.closest("td").querySelector(".truncated-value")
            this.openPopup(value)
            return
        }

        const value = event.target.closest(".truncated-value")

        if (value && value.classList.contains("is-truncated")) {
            // LinkedIn links should retain their normal navigation behavior.
            if (value.tagName === "A") return

            event.preventDefault()
            this.openPopup(value)
        }
    }

  handleKeydown(event) {
    const value = event.target.closest(".truncated-value")

    // Native links already support Enter.
    if (value?.tagName === "A") return

    if (value?.classList.contains("is-truncated") &&
        (event.key === "Enter" || event.key === " ")) {
      event.preventDefault()
      this.openPopup(value)
    }
  }

  createPopup() {
    this.popup = document.createElement("div")
    this.popup.className = "alumni-value-popover"
    this.popup.setAttribute("popover", "auto")
    this.popup.setAttribute("role", "dialog")
    this.popup.setAttribute("aria-label", "Full field value")
    this.popup.setAttribute("tabindex", "-1")

    document.body.appendChild(this.popup)
  }

  openPopup(value) {
    const cell = value.closest("td")
    const heading = this.element.querySelectorAll("thead th")[cell.cellIndex]
    const title = heading?.textContent.trim() || "Full value"

    this.popup.replaceChildren()

    const header = document.createElement("div")
    header.className = "alumni-value-popover-header"

    const label = document.createElement("strong")
    label.textContent = title

    const close = document.createElement("button")
    close.type = "button"
    close.className = "alumni-value-popover-close"
    close.textContent = "×"
    close.setAttribute("aria-label", "Close popup")
    close.addEventListener("click", () => this.popup.hidePopover())

    header.append(label, close)

    const content = document.createElement("div")
    content.className = "alumni-value-popover-content"

    if (value.tagName === "A") {
      const link = document.createElement("a")
      link.href = value.href
      link.target = "_blank"
      link.rel = "noopener noreferrer"
      link.textContent = value.textContent.trim()
      content.appendChild(link)
    } else {
      content.textContent = value.textContent.trim()
    }

    this.popup.append(header, content)
    this.popup.showPopover()

    // Position the popup near the selected cell.
    const rect = value.getBoundingClientRect()
    const popupWidth = this.popup.offsetWidth
    const popupHeight = this.popup.offsetHeight

    const left = Math.max(
      8,
      Math.min(rect.left, window.innerWidth - popupWidth - 8)
    )

    const top = rect.bottom + 8 + popupHeight <= window.innerHeight
      ? rect.bottom + 8
      : Math.max(8, rect.top - popupHeight - 8)

    this.popup.style.left = `${left}px`
    this.popup.style.top = `${top}px`

    this.popup.focus()
  }
}
