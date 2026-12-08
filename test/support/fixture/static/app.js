// The fixture page: a plain LiveView socket, the custom elements the shadow-DOM
// tests walk, and the deliberate error pages the failure-capture tests trigger.
const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

class DeepInner extends HTMLElement {
  connectedCallback() {
    const root = this.attachShadow({mode: "open"})
    root.innerHTML = `<button id="deep-button">Deep button</button>
      <span class="deep-text">Hidden in shadow</span>`
    root.querySelector("button").addEventListener("click", () => {
      root.querySelector(".deep-text").textContent = "Clicked"
    })
  }
}

class DeepBox extends HTMLElement {
  connectedCallback() {
    const root = this.attachShadow({mode: "open"})
    root.innerHTML = `<deep-inner></deep-inner>`
  }
}

customElements.define("deep-inner", DeepInner)
customElements.define("deep-box", DeepBox)

const liveSocket = new LiveView.LiveSocket("/live", Phoenix.Socket, {
  params: () => ({_csrf_token: csrfToken})
})

liveSocket.connect()

if (window.location.pathname === "/console-error") console.error("fixture console error")
if (window.location.pathname === "/page-error") {
  window.setTimeout(() => {
    throw new Error("fixture page error")
  }, 0)
}
if (window.location.pathname === "/fetches-500") fetch("/boom")
