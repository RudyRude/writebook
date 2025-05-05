import { Controller } from "@hotwired/stimulus"
import SyncService from "../services/sync_service"

/**
 * Offline Controller
 * 
 * Handles offline functionality for the editor.
 * Provides UI indicators for offline status.
 * Manages autosave to local storage.
 * Handles conflict resolution.
 */
export default class extends Controller {
  static values = {
    bookId: Number,
    chapterId: Number,
    version: Number
  }
  
  static targets = [
    "editor", 
    "status", 
    "syncStatus", 
    "conflictModal", 
    "conflictLocalContent", 
    "conflictServerContent", 
    "conflictMergedContent",
    "keepLocalButton",
    "keepServerButton",
    "keepMergedButton",
    "autosaveStatus"
  ]
  
  connect() {
    // Initialize sync service
    this.syncService = new SyncService();
    
    // Set up event listeners
    this.syncService.addListener('statusChange', this.handleStatusChange.bind(this));
    this.syncService.addListener('syncComplete', this.handleSyncComplete.bind(this));
    this.syncService.addListener('syncError', this.handleSyncError.bind(this));
    this.syncService.addListener('conflictDetected', this.handleConflictDetected.bind(this));
    
    // Set initial status
    this.updateStatusIndicator(this.syncService.isOnline);
    
    // Set up autosave
    if (this.hasEditorTarget) {
      this.setupAutosave();
    }
    
    // Check for pending changes
    this.checkPendingChanges();
  }
  
  disconnect() {
    // Remove event listeners
    this.syncService.removeListener('statusChange', this.handleStatusChange.bind(this));
    this.syncService.removeListener('syncComplete', this.handleSyncComplete.bind(this));
    this.syncService.removeListener('syncError', this.handleSyncError.bind(this));
    this.syncService.removeListener('conflictDetected', this.handleConflictDetected.bind(this));
    
    // Clear autosave timeout
    if (this.autosaveTimeout) {
      clearTimeout(this.autosaveTimeout);
    }
  }
  
  /**
   * Handle online status change
   * @param {Object} data - The status data
   */
  handleStatusChange(data) {
    this.updateStatusIndicator(data.online);
    
    if (data.online) {
      this.updateSyncStatus('Syncing changes...');
    }
  }
  
  /**
   * Handle sync complete
   * @param {Object} data - The sync data
   */
  handleSyncComplete(data) {
    if (data.changesCount > 0) {
      this.updateSyncStatus(`Synced ${data.changesCount} changes`);
      
      // Reset status after 3 seconds
      setTimeout(() => {
        this.updateSyncStatus('All changes synced');
      }, 3000);
    } else {
      this.updateSyncStatus('All changes synced');
    }
  }
  
  /**
   * Handle sync error
   * @param {Object} data - The error data
   */
  handleSyncError(data) {
    this.updateSyncStatus(`Sync error: ${data.error}`);
  }
  
  /**
   * Handle conflict detected
   * @param {Object} data - The conflict data
   */
  handleConflictDetected(data) {
    if (this.hasConflictModalTarget) {
      this.currentConflict = data.change;
      
      // Get server content
      fetch(`/books/${data.change.bookId}/chapters/${data.change.chapterId}.json`)
        .then(response => response.json())
        .then(serverData => {
          // Show conflict resolution modal
          this.conflictLocalContentTarget.value = data.change.content;
          this.conflictServerContentTarget.value = serverData.content;
          
          // Create a simple merged version (this could be improved with a proper diff algorithm)
          this.conflictMergedContentTarget.value = this.simpleMerge(
            data.change.content,
            serverData.content
          );
          
          // Show the modal
          this.conflictModalTarget.classList.remove('hidden');
        })
        .catch(error => {
          console.error('Error fetching server content for conflict resolution:', error);
          this.updateSyncStatus(`Error resolving conflict: ${error.message}`);
        });
    } else {
      console.warn('Conflict detected but no conflict modal target found');
    }
  }
  
  /**
   * Update status indicator
   * @param {boolean} online - Whether the user is online
   */
  updateStatusIndicator(online) {
    if (this.hasStatusTarget) {
      if (online) {
        this.statusTarget.textContent = 'Online';
        this.statusTarget.classList.remove('text-red-500');
        this.statusTarget.classList.add('text-green-500');
      } else {
        this.statusTarget.textContent = 'Offline';
        this.statusTarget.classList.remove('text-green-500');
        this.statusTarget.classList.add('text-red-500');
      }
    }
  }
  
  /**
   * Update sync status
   * @param {string} message - The status message
   */
  updateSyncStatus(message) {
    if (this.hasSyncStatusTarget) {
      this.syncStatusTarget.textContent = message;
    }
  }
  
  /**
   * Set up autosave
   */
  setupAutosave() {
    let lastSavedContent = this.editorTarget.value;
    
    this.editorTarget.addEventListener('input', () => {
      if (this.hasAutosaveStatusTarget) {
        this.autosaveStatusTarget.textContent = 'Unsaved changes';
      }
      
      // Clear existing timeout
      if (this.autosaveTimeout) {
        clearTimeout(this.autosaveTimeout);
      }
      
      // Set new timeout to save after 1 second of inactivity
      this.autosaveTimeout = setTimeout(() => {
        this.saveContent();
      }, 1000);
    });
    
    // Load content from offline storage if available
    this.loadContent();
  }
  
  /**
   * Save content
   */
  async saveContent() {
    if (!this.hasEditorTarget || !this.hasBookIdValue || !this.hasChapterIdValue) {
      return;
    }
    
    const content = this.editorTarget.value;
    const version = this.hasVersionValue ? this.versionValue : 1;
    
    if (this.hasAutosaveStatusTarget) {
      this.autosaveStatusTarget.textContent = 'Saving...';
    }
    
    try {
      const savedToServer = await this.syncService.saveChapterContent(
        this.bookIdValue,
        this.chapterIdValue,
        content,
        version
      );
      
      if (savedToServer) {
        if (this.hasAutosaveStatusTarget) {
          this.autosaveStatusTarget.textContent = 'Saved to server';
          
          // Reset status after 3 seconds
          setTimeout(() => {
            this.autosaveStatusTarget.textContent = 'Changes are saved automatically';
          }, 3000);
        }
      } else {
        if (this.hasAutosaveStatusTarget) {
          this.autosaveStatusTarget.textContent = 'Saved locally (offline)';
        }
      }
    } catch (error) {
      console.error('Error saving content:', error);
      
      if (this.hasAutosaveStatusTarget) {
        this.autosaveStatusTarget.textContent = `Error saving: ${error.message}`;
      }
    }
  }
  
  /**
   * Load content from offline storage
   */
  async loadContent() {
    if (!this.hasEditorTarget || !this.hasBookIdValue || !this.hasChapterIdValue) {
      return;
    }
    
    try {
      const chapter = await this.syncService.getChapterContent(
        this.bookIdValue,
        this.chapterIdValue
      );
      
      if (chapter && chapter.content) {
        this.editorTarget.value = chapter.content;
        
        if (this.hasVersionValue && chapter.version > this.versionValue) {
          this.versionValue = chapter.version;
        }
      }
    } catch (error) {
      console.error('Error loading content from offline storage:', error);
    }
  }
  
  /**
   * Check for pending changes
   */
  async checkPendingChanges() {
    try {
      const pendingChanges = await this.syncService.offlineStorage.getPendingChanges();
      
      if (pendingChanges.length > 0) {
        this.updateSyncStatus(`${pendingChanges.length} changes pending sync`);
        
        if (this.syncService.isOnline) {
          this.syncService.syncChanges();
        }
      } else {
        this.updateSyncStatus('All changes synced');
      }
    } catch (error) {
      console.error('Error checking pending changes:', error);
    }
  }
  
  /**
   * Simple merge of two texts
   * @param {string} local - The local content
   * @param {string} server - The server content
   * @returns {string} The merged content
   */
  simpleMerge(local, server) {
    // This is a very simple merge strategy
    // A more sophisticated diff algorithm would be better
    const localLines = local.split('\n');
    const serverLines = server.split('\n');
    
    // Find common lines at the beginning
    let commonStart = 0;
    while (
      commonStart < localLines.length && 
      commonStart < serverLines.length && 
      localLines[commonStart] === serverLines[commonStart]
    ) {
      commonStart++;
    }
    
    // Find common lines at the end
    let commonEnd = 0;
    while (
      commonEnd < localLines.length - commonStart && 
      commonEnd < serverLines.length - commonStart && 
      localLines[localLines.length - 1 - commonEnd] === serverLines[serverLines.length - 1 - commonEnd]
    ) {
      commonEnd++;
    }
    
    // Extract the different parts
    const localDiff = localLines.slice(commonStart, localLines.length - commonEnd);
    const serverDiff = serverLines.slice(commonStart, serverLines.length - commonEnd);
    
    // Combine the parts
    const mergedLines = [
      ...localLines.slice(0, commonStart),
      '<<<<<<< LOCAL',
      ...localDiff,
      '=======',
      ...serverDiff,
      '>>>>>>> SERVER',
      ...localLines.slice(localLines.length - commonEnd)
    ];
    
    return mergedLines.join('\n');
  }
  
  /**
   * Resolve conflict with local content
   */
  resolveWithLocal() {
    if (this.currentConflict) {
      this.syncService.resolveConflict(this.currentConflict.id, 'keep-local')
        .then(() => {
          this.closeConflictModal();
          this.updateSyncStatus('Conflict resolved with local changes');
        })
        .catch(error => {
          console.error('Error resolving conflict:', error);
          this.updateSyncStatus(`Error resolving conflict: ${error.message}`);
        });
    }
  }
  
  /**
   * Resolve conflict with server content
   */
  resolveWithServer() {
    if (this.currentConflict) {
      this.syncService.resolveConflict(this.currentConflict.id, 'keep-server')
        .then(() => {
          this.closeConflictModal();
          this.updateSyncStatus('Conflict resolved with server changes');
          
          // Reload the page to get the server content
          window.location.reload();
        })
        .catch(error => {
          console.error('Error resolving conflict:', error);
          this.updateSyncStatus(`Error resolving conflict: ${error.message}`);
        });
    }
  }
  
  /**
   * Resolve conflict with merged content
   */
  resolveWithMerged() {
    if (this.currentConflict && this.hasConflictMergedContentTarget) {
      const mergedContent = this.conflictMergedContentTarget.value;
      
      this.syncService.resolveConflict(this.currentConflict.id, 'merge', mergedContent)
        .then(() => {
          this.closeConflictModal();
          this.updateSyncStatus('Conflict resolved with merged changes');
          
          // Update the editor with the merged content
          if (this.hasEditorTarget) {
            this.editorTarget.value = mergedContent;
          }
        })
        .catch(error => {
          console.error('Error resolving conflict:', error);
          this.updateSyncStatus(`Error resolving conflict: ${error.message}`);
        });
    }
  }
  
  /**
   * Close the conflict modal
   */
  closeConflictModal() {
    if (this.hasConflictModalTarget) {
      this.conflictModalTarget.classList.add('hidden');
      this.currentConflict = null;
    }
  }
  
  /**
   * Force sync changes
   */
  forceSync() {
    if (this.syncService.isOnline) {
      this.updateSyncStatus('Syncing changes...');
      this.syncService.syncChanges();
    } else {
      this.updateSyncStatus('Cannot sync while offline');
    }
  }
}