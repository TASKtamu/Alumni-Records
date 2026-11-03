
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["submit", "status"]
  static values = { returnUrl: String }

  async download(event) {
    event.preventDefault()

    const checked = this.element.querySelectorAll('input[name="columns[]"]:checked')

    if (checked.length === 0) {
      this.statusTarget.textContent = "Please select at least one field."
      return
    }

    this.submitTarget.disabled = true
    this.statusTarget.textContent = "Preparing your XLSX file..."

    try {
      const url = new URL(this.element.action)
      const formData = new FormData(this.element)

      for (const [key, value] of formData.entries()) {
        url.searchParams.append(key, value)
      }

      const response = await fetch(url, {
        credentials: "same-origin",
        headers: {
          Accept: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        }
      })

      if (!response.ok ||
          !response.headers.get("Content-Type")?.includes("spreadsheetml.sheet")) {
        throw new Error("Export failed")
      }

      const blob = await response.blob()
      const downloadUrl = URL.createObjectURL(blob)

      const link = document.createElement("a")
      link.href = downloadUrl
      link.download = `task-alumni-${new Date().toLocaleDateString("en-CA")}.xlsx`

      document.body.appendChild(link)
      link.click()
      link.remove()

      // Release the temporary URL after the download has started.
      setTimeout(() => URL.revokeObjectURL(downloadUrl), 1000)

      // Return to the alumni directory.
      window.location.assign(this.returnUrlValue)
    } catch (error) {
      this.statusTarget.textContent = "Unable to download the file. Please try again."
      this.submitTarget.disabled = false
      console.error(error)
    }
  }
  
  selectAll() {
    this.element.querySelectorAll('input[name="columns[]"]').forEach((checkbox) => {
      checkbox.checked = true
    })

    this.statusTarget.textContent = ""
  }

  clearAll() {
    this.element.querySelectorAll('input[name="columns[]"]').forEach((checkbox) => {
      checkbox.checked = false
    })

    this.statusTarget.textContent = ""
  }
}
