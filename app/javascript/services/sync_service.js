/**
 * SyncService
 * 
 * Handles online/offline detection and synchronization of offline changes.
 * Provides a queue for changes made while offline.
 * Implements conflict resolution strategy.
 */
import OfflineStorageService from './offline_storage_service';

export default class SyncService {
  constructor() {
    this.offlineStorage = new OfflineStorageService();
    this.isOnline = navigator.onLine;
    this.syncInProgress = false;
    this.syncQueue = [];
    this.listeners = {
      statusChange: [],
      syncComplete: [],
      syncError: [],
      conflictDetected: []
    };

    // Set up event listeners for online/offline events
    window.addEventListener('online', this.handleOnlineStatus.bind(this));
    window.addEventListener('offline', this.handleOnlineStatus.bind(this));
  }

  /**
   * Handle online status change
   */
  handleOnlineStatus() {
    const wasOnline = this.isOnline;
    this.isOnline = navigator.onLine;
    
    // Notify listeners of status change
    if (wasOnline !== this.isOnline) {
      this.notifyListeners('statusChange', { online: this.isOnline });
      
      // If we're back online, start syncing
      if (this.isOnline) {
        this.syncChanges();
      }
    }
  }

  /**
   * Add a listener for a specific event
   * @param {string} event - The event to listen for
   * @param {Function} callback - The callback function
   */
  addListener(event, callback) {
    if (this.listeners[event]) {
      this.listeners[event].push(callback);
    }
  }

  /**
   * Remove a listener for a specific event
   * @param {string} event - The event to listen for
   * @param {Function} callback - The callback function
   */
  removeListener(event, callback) {
    if (this.listeners[event]) {
      this.listeners[event] = this.listeners[event].filter(cb => cb !== callback);
    }
  }

  /**
   * Notify all listeners of an event
   * @param {string} event - The event to notify about
   * @param {Object} data - The data to pass to the listeners
   */
  notifyListeners(event, data) {
    if (this.listeners[event]) {
      this.listeners[event].forEach(callback => callback(data));
    }
  }

  /**
   * Save chapter content
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @param {string} content - The chapter content
   * @param {number} version - The version of the content
   * @returns {Promise} A promise that resolves when the content is saved
   */
  async saveChapterContent(bookId, chapterId, content, version) {
    // Save to offline storage first
    await this.offlineStorage.saveChapterContent(bookId, chapterId, content, version);
    
    // If online, save to server immediately
    if (this.isOnline) {
      try {
        await this.saveToServer(bookId, chapterId, content);
      } catch (error) {
        console.error('Error saving to server:', error);
        // If server save fails, add to changes queue
        await this.offlineStorage.addChange(bookId, chapterId, content, version);
        return false;
      }
      return true;
    } else {
      // If offline, add to changes queue
      await this.offlineStorage.addChange(bookId, chapterId, content, version);
      return false;
    }
  }

  /**
   * Save content to server
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @param {string} content - The chapter content
   * @returns {Promise} A promise that resolves when the content is saved to the server
   */
  async saveToServer(bookId, chapterId, content) {
    const csrfToken = document.querySelector('meta[name="csrf-token"]').content;
    
    const response = await fetch(`/books/${bookId}/chapters/autosave`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': csrfToken
      },
      body: JSON.stringify({
        chapter_id: chapterId,
        content: content
      })
    });
    
    if (!response.ok) {
      throw new Error(`Server responded with ${response.status}: ${response.statusText}`);
    }
    
    const data = await response.json();
    if (data.status !== 'success') {
      throw new Error(data.message || 'Unknown error saving to server');
    }
    
    return data;
  }

  /**
   * Get chapter content
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @returns {Promise} A promise that resolves with the chapter content
   */
  async getChapterContent(bookId, chapterId) {
    // Try to get from offline storage first
    const offlineChapter = await this.offlineStorage.getChapterContent(bookId, chapterId);
    
    if (offlineChapter) {
      return offlineChapter;
    }
    
    // If not in offline storage and online, get from server
    if (this.isOnline) {
      try {
        const response = await fetch(`/books/${bookId}/chapters/${chapterId}.json`);
        if (!response.ok) {
          throw new Error(`Server responded with ${response.status}: ${response.statusText}`);
        }
        
        const data = await response.json();
        
        // Save to offline storage
        await this.offlineStorage.saveChapterContent(bookId, chapterId, data.content, data.version || 1);
        
        return {
          bookId,
          chapterId,
          content: data.content,
          version: data.version || 1,
          updatedAt: new Date().toISOString()
        };
      } catch (error) {
        console.error('Error getting chapter from server:', error);
        return null;
      }
    }
    
    return null;
  }

  /**
   * Sync changes with the server
   * @returns {Promise} A promise that resolves when all changes are synced
   */
  async syncChanges() {
    if (!this.isOnline || this.syncInProgress) {
      return;
    }
    
    this.syncInProgress = true;
    
    try {
      // Get all pending changes
      const pendingChanges = await this.offlineStorage.getPendingChanges();
      
      if (pendingChanges.length === 0) {
        this.syncInProgress = false;
        this.notifyListeners('syncComplete', { changesCount: 0 });
        return;
      }
      
      // Process each change
      for (const change of pendingChanges) {
        try {
          // Check for conflicts
          const serverResponse = await fetch(`/books/${change.bookId}/chapters/${change.chapterId}/version`);
          if (!serverResponse.ok) {
            throw new Error(`Server responded with ${serverResponse.status}: ${serverResponse.statusText}`);
          }
          
          const serverData = await serverResponse.json();
          const serverVersion = serverData.version || 1;
          
          if (serverVersion > change.version) {
            // Conflict detected
            this.notifyListeners('conflictDetected', {
              change,
              serverVersion
            });
            
            // Mark as conflict
            await this.offlineStorage.updateChangeStatus(change.id, 'conflict', 'Server version is newer');
          } else {
            // No conflict, save to server
            await this.saveToServer(change.bookId, change.chapterId, change.content);
            
            // Mark as synced
            await this.offlineStorage.updateChangeStatus(change.id, 'synced');
          }
        } catch (error) {
          console.error('Error syncing change:', error);
          await this.offlineStorage.updateChangeStatus(change.id, 'error', error.message);
          this.notifyListeners('syncError', { change, error: error.message });
        }
      }
      
      // Clean up synced changes
      await this.offlineStorage.clearSyncedChanges();
      
      this.notifyListeners('syncComplete', { changesCount: pendingChanges.length });
    } catch (error) {
      console.error('Error during sync process:', error);
      this.notifyListeners('syncError', { error: error.message });
    } finally {
      this.syncInProgress = false;
    }
  }

  /**
   * Resolve a conflict
   * @param {number} changeId - The change ID
   * @param {string} resolution - The resolution type ('keep-local', 'keep-server', 'merge')
   * @param {string} mergedContent - The merged content (only for 'merge' resolution)
   * @returns {Promise} A promise that resolves when the conflict is resolved
   */
  async resolveConflict(changeId, resolution, mergedContent = null) {
    const transaction = await this.offlineStorage.db.transaction(['changes'], 'readwrite');
    const changesStore = transaction.objectStore('changes');
    const request = changesStore.get(changeId);
    
    return new Promise((resolve, reject) => {
      request.onsuccess = async (event) => {
        const change = event.target.result;
        if (!change) {
          reject(new Error(`Change with ID ${changeId} not found`));
          return;
        }
        
        try {
          if (resolution === 'keep-local') {
            // Keep local changes
            await this.saveToServer(change.bookId, change.chapterId, change.content);
            await this.offlineStorage.updateChangeStatus(changeId, 'synced');
          } else if (resolution === 'keep-server') {
            // Keep server version
            await this.offlineStorage.updateChangeStatus(changeId, 'discarded');
          } else if (resolution === 'merge' && mergedContent) {
            // Use merged content
            await this.saveToServer(change.bookId, change.chapterId, mergedContent);
            await this.offlineStorage.updateChangeStatus(changeId, 'synced');
          } else {
            reject(new Error('Invalid resolution type'));
            return;
          }
          
          resolve();
        } catch (error) {
          console.error('Error resolving conflict:', error);
          reject(error);
        }
      };
      
      request.onerror = (event) => {
        reject(event.target.error);
      };
    });
  }

  /**
   * Get all conflicts
   * @returns {Promise} A promise that resolves with all conflicts
   */
  async getConflicts() {
    const transaction = await this.offlineStorage.db.transaction(['changes'], 'readonly');
    const changesStore = transaction.objectStore('changes');
    const index = changesStore.index('by_status');
    const request = index.getAll('conflict');
    
    return new Promise((resolve, reject) => {
      request.onsuccess = (event) => {
        resolve(event.target.result);
      };
      
      request.onerror = (event) => {
        reject(event.target.error);
      };
    });
  }
}