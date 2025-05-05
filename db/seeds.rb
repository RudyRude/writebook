# This file should contain all the record creation needed to seed the database with its default values.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# Create admin user
admin = User.create!(
  username: 'admin',
  email: 'admin@example.com',
  password: 'password',
  password_confirmation: 'password',
  is_admin: true
)

puts "Created admin user: #{admin.email}"

# Create regular users
user1 = User.create!(
  username: 'john',
  email: 'john@example.com',
  password: 'password',
  password_confirmation: 'password'
)

user2 = User.create!(
  username: 'jane',
  email: 'jane@example.com',
  password: 'password',
  password_confirmation: 'password'
)

puts "Created regular users: #{user1.email}, #{user2.email}"

# Initialize services
book_service = BookService.new
file_storage_service = FileStorageService.new

# Create books for admin
book1 = Book.new(
  title: 'Getting Started with Writebook',
  description: 'A comprehensive guide to using the Writebook platform for collaborative book writing.',
  is_public: true
)
book1.owner = admin
book1.save!

# Create directory and metadata
file_storage_service.ensure_book_directory(book1)
file_storage_service.write_book_metadata(book1)

# Create chapters for book1
chapter1 = book_service.create_chapter(book1, {
  title: 'Introduction',
  position: 1
}, admin)

chapter1_content = <<~MARKDOWN
# Introduction

Welcome to Writebook, a lightweight, minimal-dependency platform for collaboratively writing and editing books in a Markdown-based format.

## What is Writebook?

Writebook is designed to be simple yet powerful, focusing on the writing experience while providing the necessary tools for collaboration. It uses Markdown for formatting, which is a simple markup language that is easy to learn and use.

## Key Features

- **Markdown-Based**: Write your content in Markdown format for easy formatting and readability.
- **Collaborative Editing**: Work together with others in real-time with automatic change propagation.
- **Role-Based Access Control**: Control who can view and edit your books with owner, editor, and reader roles.
- **File-Based Storage**: Content is stored in files, making it easy to back up and version control.
- **Real-Time Updates**: Changes are propagated in real-time to all collaborators.
- **Image Support**: Upload and include images in your books.
- **Export Options**: Export your books as HTML, PDF, or EPUB for sharing and publishing.

Let's get started!
MARKDOWN

book_service.update_chapter_content(chapter1, chapter1_content, admin)

chapter2 = book_service.create_chapter(book1, {
  title: 'Writing with Markdown',
  position: 2
}, admin)

chapter2_content = <<~MARKDOWN
# Writing with Markdown

Markdown is a lightweight markup language that is easy to write and read. It's designed to be converted to HTML and other formats.

## Basic Syntax

### Headers

```
# H1
## H2
### H3
#### H4
##### H5
###### H6
```

### Emphasis

```
*italic* or _italic_
**bold** or __bold__
**_bold and italic_**
```

### Lists

Unordered list:
```
- Item 1
- Item 2
  - Subitem 2.1
  - Subitem 2.2
```

Ordered list:
```
1. Item 1
2. Item 2
   1. Subitem 2.1
   2. Subitem 2.2
```

### Links

```
[Link text](https://example.com)
```

### Images

```
![Alt text](image-url.jpg)
```

### Code

Inline code: \`code\`

Code block:
\`\`\`
function example() {
  return "Hello, world!";
}
\`\`\`

## Advanced Syntax

### Tables

```
| Header 1 | Header 2 |
|----------|----------|
| Cell 1   | Cell 2   |
| Cell 3   | Cell 4   |
```

### Blockquotes

```
> This is a blockquote.
> It can span multiple lines.
```

### Horizontal Rule

```
---
```

## Writebook Extensions

Writebook supports all standard Markdown syntax and adds some additional features:

- **Image Uploads**: You can upload images and include them in your content.
- **Collaborative Editing**: Multiple users can edit the same document simultaneously.
- **Real-Time Preview**: See how your Markdown will look as you type.

Happy writing!
MARKDOWN

book_service.update_chapter_content(chapter2, chapter2_content, admin)

puts "Created book: #{book1.title} with #{book1.chapters.count} chapters"

# Create book for user1
book2 = Book.new(
  title: 'My Private Book',
  description: 'This is a private book that only the owner and collaborators can see.',
  is_public: false
)
book2.owner = user1
book2.save!

# Create directory and metadata
file_storage_service.ensure_book_directory(book2)
file_storage_service.write_book_metadata(book2)

# Create chapters for book2
chapter3 = book_service.create_chapter(book2, {
  title: 'My First Chapter',
  position: 1
}, user1)

chapter3_content = <<~MARKDOWN
# My First Chapter

This is the content of my first chapter. It's a private book, so only I and my collaborators can see it.

## Section 1

Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed euismod, nisl nec ultricies ultricies, nunc nisl ultricies nunc, nec ultricies nisl nec ultricies ultricies nunc.

## Section 2

Sed euismod, nisl nec ultricies ultricies, nunc nisl ultricies nunc, nec ultricies nisl nec ultricies ultricies nunc.
MARKDOWN

book_service.update_chapter_content(chapter3, chapter3_content, user1)

puts "Created book: #{book2.title} with #{book2.chapters.count} chapters"

# Create book for user2 and share with user1
book3 = Book.new(
  title: 'Collaborative Book',
  description: 'This book is being written collaboratively by multiple authors.',
  is_public: true
)
book3.owner = user2
book3.save!

# Create directory and metadata
file_storage_service.ensure_book_directory(book3)
file_storage_service.write_book_metadata(book3)

# Create chapters for book3
chapter4 = book_service.create_chapter(book3, {
  title: 'Collaborative Chapter',
  position: 1
}, user2)

chapter4_content = <<~MARKDOWN
# Collaborative Chapter

This chapter is being written collaboratively by multiple authors.

## Benefits of Collaboration

- **Diverse Perspectives**: Multiple authors bring different viewpoints and ideas.
- **Faster Writing**: Divide the work among multiple authors to complete the book faster.
- **Better Quality**: More eyes on the content means more opportunities to catch errors and improve the writing.

## How to Collaborate Effectively

1. **Communicate**: Keep the lines of communication open among all collaborators.
2. **Define Roles**: Clearly define who is responsible for what parts of the book.
3. **Set Deadlines**: Establish clear deadlines for each phase of the writing process.
4. **Review Each Other's Work**: Regularly review and provide feedback on each other's contributions.
MARKDOWN

book_service.update_chapter_content(chapter4, chapter4_content, user2)

# Share book3 with user1 as editor
book_service.grant_access(book3, user1, 'editor', user2)

puts "Created book: #{book3.title} with #{book3.chapters.count} chapters and shared with #{user1.username}"

puts "Seed data creation completed successfully!"
