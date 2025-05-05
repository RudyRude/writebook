import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="collaboration"
export default class extends Controller {
  static values = {
    bookId: Number,
    url: String
  }
  
  static targets = ["status", "notification"]
  
  connect() {
    if (this.hasBookIdValue) {
      this.connectSSE()
    }
  }
  
  disconnect() {
    this.disconnectSSE()
  }
  
  connectSSE() {
    // Close any existing connection
    this.disconnectSSE()
    
    // Set status to connecting if status target exists
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = "Connecting..."
      this.statusTarget.classList.remove("text-green-500", "text-red-500")
      this.statusTarget.classList.add("text-yellow-500")
    }
    
    // Create a new EventSource connection
    const url = this.hasUrlValue ? this.urlValue : `/books/${this.bookIdValue}/chapters/events`
    this.eventSource = new EventSource(url)
    
    // Set up event handlers
    this.eventSource.onopen = this.handleOpen.bind(this)
    this.eventSource.onerror = this.handleError.bind(this)
    
    // Set up event listeners for different event types
    this.eventSource.addEventListener("ping", this.handlePing.bind(this))
    this.eventSource.addEventListener("chapter_updated", this.handleChapterUpdated.bind(this))
    this.eventSource.addEventListener("chapter_created", this.handleChapterCreated.bind(this))
    this.eventSource.addEventListener("chapter_deleted", this.handleChapterDeleted.bind(this))
    this.eventSource.addEventListener("chapter_moved", this.handleChapterMoved.bind(this))
    this.eventSource.addEventListener("book_updated", this.handleBookUpdated.bind(this))
    this.eventSource.addEventListener("access_granted", this.handleAccessGranted.bind(this))
    this.eventSource.addEventListener("access_revoked", this.handleAccessRevoked.bind(this))
  }
  
  disconnectSSE() {
    if (this.eventSource) {
      this.eventSource.close()
      this.eventSource = null
      
      // Update status if status target exists
      if (this.hasStatusTarget) {
        this.statusTarget.textContent = "Disconnected"
        this.statusTarget.classList.remove("text-green-500", "text-yellow-500")
        this.statusTarget.classList.add("text-red-500")
      }
    }
  }
  
  // Event handlers
  handleOpen(event) {
    console.log("SSE connection opened")
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = "Connected"
      this.statusTarget.classList.remove("text-yellow-500", "text-red-500")
      this.statusTarget.classList.add("text-green-500")
    }
  }
  
  handleError(event) {
    console.error("SSE connection error", event)
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = "Connection error"
      this.statusTarget.classList.remove("text-green-500", "text-yellow-500")
      this.statusTarget.classList.add("text-red-500")
    }
    
    // Try to reconnect after a delay
    setTimeout(() => {
      if (this.eventSource) {
        this.connectSSE()
      }
    }, 5000)
  }
  
  handlePing(event) {
    // Just a keep-alive ping, no need to do anything
    console.log("Ping received")
  }
  
  handleChapterUpdated(event) {
    const data = JSON.parse(event.data)
    console.log("Chapter updated", data)
    
    // Show notification
    this.showNotification(`Chapter "${data.data.title}" was updated by ${data.data.updated_by}`)
    
    // If we're on the chapter page that was updated, reload the content
    const currentChapterId = this.getCurrentChapterId()
    if (currentChapterId && currentChapterId === data.data.chapter_id) {
      // If content was updated and we're not in edit mode, reload the page
      if (data.data.content_updated && !window.location.href.includes('/edit')) {
        window.location.reload()
      }
    }
    
    // If we're on the book page, update the chapter list
    if (this.isBookPage()) {
      this.refreshChapterList()
    }
  }
  
  handleChapterCreated(event) {
    const data = JSON.parse(event.data)
    console.log("Chapter created", data)
    
    // Show notification
    this.showNotification(`New chapter "${data.data.title}" was created by ${data.data.created_by}`)
    
    // If we're on the book page, update the chapter list
    if (this.isBookPage()) {
      this.refreshChapterList()
    }
  }
  
  handleChapterDeleted(event) {
    const data = JSON.parse(event.data)
    console.log("Chapter deleted", data)
    
    // Show notification
    this.showNotification(`Chapter "${data.data.title}" was deleted by ${data.data.deleted_by}`)
    
    // If we're on the deleted chapter page, redirect to the book page
    const currentChapterId = this.getCurrentChapterId()
    if (currentChapterId && currentChapterId === data.data.chapter_id) {
      window.location.href = `/books/${data.book_id}`
    }
    
    // If we're on the book page, update the chapter list
    if (this.isBookPage()) {
      this.refreshChapterList()
    }
  }
  
  handleChapterMoved(event) {
    const data = JSON.parse(event.data)
    console.log("Chapter moved", data)
    
    // Show notification
    this.showNotification(`Chapter "${data.data.title}" was moved by ${data.data.moved_by}`)
    
    // If we're on the book page, update the chapter list
    if (this.isBookPage()) {
      this.refreshChapterList()
    }
  }
  
  handleBookUpdated(event) {
    const data = JSON.parse(event.data)
    console.log("Book updated", data)
    
    // Show notification
    this.showNotification(`Book was updated by ${data.data.updated_by}`)
    
    // If we're on the book page, reload the page to show updated info
    if (this.isBookPage()) {
      window.location.reload()
    }
  }
  
  handleAccessGranted(event) {
    const data = JSON.parse(event.data)
    console.log("Access granted", data)
    
    // Show notification
    this.showNotification(`Access was granted to ${data.data.username} with role ${data.data.role}`)
  }
  
  handleAccessRevoked(event) {
    const data = JSON.parse(event.data)
    console.log("Access revoked", data)
    
    // Show notification
    this.showNotification(`Access was revoked from ${data.data.username}`)
    
    // If our access was revoked, redirect to the home page
    if (data.data.user_id === this.getCurrentUserId()) {
      window.location.href = "/"
    }
  }
  
  // Helper methods
  showNotification(message) {
    if (this.hasNotificationTarget) {
      this.notificationTarget.textContent = message
      this.notificationTarget.classList.remove("hidden")
      
      // Hide the notification after 5 seconds
      setTimeout(() => {
        this.notificationTarget.classList.add("hidden")
      }, 5000)
    } else {
      console.log("Notification:", message)
    }
  }
  
  getCurrentChapterId() {
    const match = window.location.pathname.match(/\/chapters\/(\d+)/)
    return match ? parseInt(match[1]) : null
  }
  
  getCurrentUserId() {
    // This would need to be set in the DOM by the server
    const userIdElement = document.getElementById("current-user-id")
    return userIdElement ? parseInt(userIdElement.dataset.userId) : null
  }
  
  isBookPage() {
    return window.location.pathname.match(/\/books\/\d+$/) !== null
  }
  
  refreshChapterList() {
    // Use Turbo to refresh just the chapter list
    const chapterList = document.getElementById("chapter-list")
    if (chapterList) {
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }
}