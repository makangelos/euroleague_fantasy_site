import { Controller } from "@hotwired/stimulus"

// Info popover: hovering the trigger shows it until the pointer leaves the trigger; clicking pins it
// open until the next click elsewhere (or Escape). Clicking the trigger again closes it.
export default class extends Controller {
  static targets = ["button", "panel"]

  connect() {
    this.pinned = false
    this.outsideClick = (event) => { if (!this.element.contains(event.target)) this.close() }
    this.escape = (event) => { if (event.key === "Escape") this.close() }
    document.addEventListener("click", this.outsideClick)
    document.addEventListener("keydown", this.escape)
  }

  disconnect() {
    document.removeEventListener("click", this.outsideClick)
    document.removeEventListener("keydown", this.escape)
  }

  hoverOpen() {
    this.show()
  }

  hoverClose() {
    if (!this.pinned) this.hide()
  }

  toggle() {
    if (this.pinned) {
      this.close()
    } else {
      this.pinned = true
      this.show()
    }
  }

  close() {
    this.pinned = false
    this.hide()
  }

  show() {
    this.panelTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  hide() {
    this.panelTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }
}
