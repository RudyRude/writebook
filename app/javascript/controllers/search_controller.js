import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="search"
export default class extends Controller {
  static targets = ["results"]

  connect() {
    this.debounceTimer = null
    this.minChars = 2
    this.resultsVisible = false
    
    // Close dropdown when clicking outside
    document.addEventListener('click', this.closeResults.bind(this))
  }
  
  disconnect() {
    document.removeEventListener('click', this.closeResults.bind(this))
  }
  
  typeahead(event) {
    const query = event.target.value.trim()
    
    // Clear previous timer
    if (this.debounceTimer) {
      clearTimeout(this.debounceTimer)
    }
    
    // Hide results if query is too short
    if (query.length < this.minChars) {
      this.hideResults()
      return
    }
    
    // Debounce the API call
    this.debounceTimer = setTimeout(() => {
      this.fetchResults(query)
    }, 300)
  }
  
  async fetchResults(query) {
    try {
      const response = await fetch(`/search/typeahead?q=${encodeURIComponent(query)}`)
      if (!response.ok) throw new Error('Network response was not ok')
      
      const data = await response.json()
      this.displayResults(data)
    } catch (error) {
      console.error('Error fetching search results:', error)
      this.hideResults()
    }
  }
  
  displayResults(results) {
    if (!results || results.length === 0) {
      this.hideResults()
      return
    }
    
    // Build results HTML
    const resultsHtml = results.map(result => {
      let iconHtml = ''
      
      if (result.type === 'book') {
        iconHtml = `
          <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5 text-indigo-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253" />
          </svg>
        `
      } else if (result.type === 'chapter') {
        iconHtml = `
          <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5 text-indigo-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
          </svg>
        `
      }
      
      return `
        <a href="${result.url}" class="flex items-center gap-3 px-4 py-2 hover:bg-gray-100">
          ${iconHtml}
          <div>
            <div class="text-gray-800">${result.title}</div>
            <div class="text-xs text-gray-500">${result.type}</div>
          </div>
        </a>
      `
    }).join('')
    
    // Update and show results
    this.resultsTarget.innerHTML = resultsHtml
    this.showResults()
  }
  
  showResults() {
    this.resultsTarget.classList.remove('hidden')
    this.resultsVisible = true
  }
  
  hideResults() {
    this.resultsTarget.classList.add('hidden')
    this.resultsVisible = false
  }
  
  closeResults(event) {
    // Only close if clicking outside the controller element
    if (this.resultsVisible && !this.element.contains(event.target)) {
      this.hideResults()
    }
  }
}