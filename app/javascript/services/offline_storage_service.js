/**
 * OfflineStorageService
 * 
 * Manages offline storage of book content using IndexedDB.
 * Provides functions to save and retrieve content from IndexedDB.
 * Handles versioning to track changes made offline.
 */
export default class OfflineStorageService {
  constructor() {
    this.dbName = 'writebook_offline_db';
    this.dbVersion = 1;
    this.db = null;
    this.initPromise = this.initDatabase();
  }

  /**
   * Initialize the IndexedDB database
   * @returns {Promise} A promise that resolves when the database is initialized
   */
  async initDatabase() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open(this.dbName, this.dbVersion);

      request.onerror = (event) => {
        console.error('Error opening IndexedDB:', event.target.error);
        reject(event.target.error);
      };

      request.onsuccess = (event) => {
        this.db = event.target.result;
        console.log('IndexedDB initialized successfully');
        resolve();
      };

      request.onupgradeneeded = (event) => {
        const db = event.target.result;

        // Create chapters store with book_id and chapter_id as index
        const chaptersStore = db.createObjectStore('chapters', { keyPath: ['bookId', 'chapterId'] });
        chaptersStore.createIndex('by_book', 'bookId', { unique: false });
        
        // Create changes store to track offline changes
        const changesStore = db.createObjectStore('changes', { 
          keyPath: 'id', 
          autoIncrement: true 
        });
        changesStore.createIndex('by_book_chapter', ['bookId', 'chapterId'], { unique: false });
        changesStore.createIndex('by_status', 'status', { unique: false });
      };
    });
  }

  /**
   * Save chapter content to IndexedDB
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @param {string} content - The chapter content
   * @param {number} version - The version of the content
   * @returns {Promise} A promise that resolves when the content is saved
   */
  async saveChapterContent(bookId, chapterId, content, version) {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['chapters'], 'readwrite');
      const chaptersStore = transaction.objectStore('chapters');

      const chapter = {
        bookId,
        chapterId,
        content,
        version,
        updatedAt: new Date().toISOString()
      };

      const request = chaptersStore.put(chapter);

      request.onsuccess = () => {
        console.log(`Chapter ${chapterId} saved offline`);
        resolve();
      };

      request.onerror = (event) => {
        console.error('Error saving chapter offline:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Get chapter content from IndexedDB
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @returns {Promise} A promise that resolves with the chapter content
   */
  async getChapterContent(bookId, chapterId) {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['chapters'], 'readonly');
      const chaptersStore = transaction.objectStore('chapters');
      const request = chaptersStore.get([bookId, chapterId]);

      request.onsuccess = (event) => {
        resolve(event.target.result);
      };

      request.onerror = (event) => {
        console.error('Error getting chapter offline:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Add a change to the changes queue
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @param {string} content - The chapter content
   * @param {number} version - The version of the content
   * @returns {Promise} A promise that resolves when the change is added
   */
  async addChange(bookId, chapterId, content, version) {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['changes'], 'readwrite');
      const changesStore = transaction.objectStore('changes');

      const change = {
        bookId,
        chapterId,
        content,
        version,
        status: 'pending',
        createdAt: new Date().toISOString()
      };

      const request = changesStore.add(change);

      request.onsuccess = (event) => {
        console.log(`Change added to queue with ID ${event.target.result}`);
        resolve(event.target.result);
      };

      request.onerror = (event) => {
        console.error('Error adding change to queue:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Get all pending changes
   * @returns {Promise} A promise that resolves with all pending changes
   */
  async getPendingChanges() {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['changes'], 'readonly');
      const changesStore = transaction.objectStore('changes');
      const index = changesStore.index('by_status');
      const request = index.getAll('pending');

      request.onsuccess = (event) => {
        resolve(event.target.result);
      };

      request.onerror = (event) => {
        console.error('Error getting pending changes:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Update change status
   * @param {number} changeId - The change ID
   * @param {string} status - The new status ('synced' or 'error')
   * @param {string} errorMessage - Optional error message
   * @returns {Promise} A promise that resolves when the status is updated
   */
  async updateChangeStatus(changeId, status, errorMessage = null) {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['changes'], 'readwrite');
      const changesStore = transaction.objectStore('changes');
      const request = changesStore.get(changeId);

      request.onsuccess = (event) => {
        const change = event.target.result;
        if (change) {
          change.status = status;
          if (errorMessage) {
            change.errorMessage = errorMessage;
          }
          change.updatedAt = new Date().toISOString();

          const updateRequest = changesStore.put(change);
          updateRequest.onsuccess = () => {
            resolve();
          };
          updateRequest.onerror = (event) => {
            reject(event.target.error);
          };
        } else {
          reject(new Error(`Change with ID ${changeId} not found`));
        }
      };

      request.onerror = (event) => {
        console.error('Error updating change status:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Get all changes for a specific chapter
   * @param {number} bookId - The book ID
   * @param {number} chapterId - The chapter ID
   * @returns {Promise} A promise that resolves with all changes for the chapter
   */
  async getChapterChanges(bookId, chapterId) {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['changes'], 'readonly');
      const changesStore = transaction.objectStore('changes');
      const index = changesStore.index('by_book_chapter');
      const request = index.getAll([bookId, chapterId]);

      request.onsuccess = (event) => {
        resolve(event.target.result);
      };

      request.onerror = (event) => {
        console.error('Error getting chapter changes:', event.target.error);
        reject(event.target.error);
      };
    });
  }

  /**
   * Clear all synced changes
   * @returns {Promise} A promise that resolves when synced changes are cleared
   */
  async clearSyncedChanges() {
    await this.initPromise;

    return new Promise((resolve, reject) => {
      const transaction = this.db.transaction(['changes'], 'readwrite');
      const changesStore = transaction.objectStore('changes');
      const index = changesStore.index('by_status');
      const request = index.openCursor('synced');

      request.onsuccess = (event) => {
        const cursor = event.target.result;
        if (cursor) {
          changesStore.delete(cursor.primaryKey);
          cursor.continue();
        } else {
          resolve();
        }
      };

      request.onerror = (event) => {
        console.error('Error clearing synced changes:', event.target.error);
        reject(event.target.error);
      };
    });
  }
}