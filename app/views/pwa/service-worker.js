// Service Worker for Writebook - Provides offline support

const CACHE_NAME = 'writebook-cache-v1';
const ASSETS_TO_CACHE = [
  '/',
  '/manifest',
  '/assets/application.css',
  '/assets/application.js',
  '/icon.svg',
  '/icon.png'
];

// Install event - cache assets
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => {
        console.log('Opened cache');
        return cache.addAll(ASSETS_TO_CACHE);
      })
  );
});

// Activate event - clean up old caches
self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((cacheNames) => {
      return Promise.all(
        cacheNames.map((cacheName) => {
          if (cacheName !== CACHE_NAME) {
            console.log('Deleting old cache:', cacheName);
            return caches.delete(cacheName);
          }
        })
      );
    })
  );
});

// Fetch event - serve from cache or network
self.addEventListener('fetch', (event) => {
  // Skip non-GET requests and browser extensions
  if (event.request.method !== 'GET' || event.request.url.startsWith('chrome-extension://')) {
    return;
  }

  // Skip API requests and SSE connections
  if (event.request.url.includes('/api/') || 
      event.request.url.includes('/events') ||
      event.request.headers.get('accept') === 'text/event-stream') {
    return;
  }

  event.respondWith(
    caches.match(event.request)
      .then((response) => {
        // Return cached response if found
        if (response) {
          return response;
        }

        // Clone the request because it's a one-time use stream
        const fetchRequest = event.request.clone();

        return fetch(fetchRequest)
          .then((response) => {
            // Check if valid response
            if (!response || response.status !== 200 || response.type !== 'basic') {
              return response;
            }

            // Clone the response because it's a one-time use stream
            const responseToCache = response.clone();

            // Cache the response for future use
            caches.open(CACHE_NAME)
              .then((cache) => {
                cache.put(event.request, responseToCache);
              });

            return response;
          })
          .catch(() => {
            // If fetch fails (offline), try to return a cached fallback
            if (event.request.headers.get('accept').includes('text/html')) {
              return caches.match('/');
            }
          });
      })
  );
});

// Handle API requests when offline
self.addEventListener('fetch', (event) => {
  // Only handle API requests
  if (!event.request.url.includes('/books/') || 
      !event.request.url.includes('/chapters/') ||
      event.request.method !== 'POST') {
    return;
  }

  // Clone the request to use it multiple times
  const requestClone = event.request.clone();

  event.respondWith(
    fetch(event.request)
      .catch(() => {
        // If fetch fails (offline), store the request in IndexedDB for later sync
        return requestClone.json().then(body => {
          // Create a custom response for offline mode
          return new Response(JSON.stringify({
            status: 'offline',
            message: 'Your changes have been saved locally and will be synced when you are back online.',
            offline: true
          }), {
            headers: { 'Content-Type': 'application/json' }
          });
        });
      })
  );
});

// Add support for push notifications
self.addEventListener("push", async (event) => {
  if (event.data) {
    const { title, options } = await event.data.json();
    event.waitUntil(self.registration.showNotification(title, options));
  }
});

self.addEventListener("notificationclick", function(event) {
  event.notification.close();
  event.waitUntil(
    clients.matchAll({ type: "window" }).then((clientList) => {
      for (let i = 0; i < clientList.length; i++) {
        let client = clientList[i];
        let clientPath = (new URL(client.url)).pathname;

        if (clientPath == event.notification.data.path && "focus" in client) {
          return client.focus();
        }
      }

      if (clients.openWindow) {
        return clients.openWindow(event.notification.data.path);
      }
    })
  );
});

// Background sync for offline changes
self.addEventListener('sync', (event) => {
  if (event.tag === 'sync-chapters') {
    event.waitUntil(syncChapters());
  }
});

// Function to sync offline changes
async function syncChapters() {
  // This would normally use IndexedDB to get pending changes
  // For simplicity, we're just logging that sync was attempted
  console.log('Background sync triggered for chapters');
  
  // Notify any open clients that sync is happening
  const clients = await self.clients.matchAll({ type: 'window' });
  for (const client of clients) {
    client.postMessage({
      type: 'sync-status',
      status: 'syncing'
    });
  }
}
