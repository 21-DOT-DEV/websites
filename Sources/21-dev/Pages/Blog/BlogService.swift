//
//  BlogService.swift
//  21-DOT-DEV/BlogService.swift
//
//  Copyright (c) 2026 Timechain Software Initiative, Inc.
//  Distributed under the MIT software license
//
//  See the accompanying file LICENSE for information
//

import Foundation

/// Service for loading and managing blog posts
struct BlogService {
    /// Resolved from this file's location so posts load from any working
    /// directory — `Sources/21-dev/Pages/Blog/` up to `Sources/`, then
    /// `../Resources/21-dev/blog` (the same `#filePath` trick
    /// `SiteGenerator` uses for its resource paths).
    private static let blogDirectory: String = {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "../Resources/21-dev/blog")
            .path
    }()

    /// Load all blog posts from the blog directory
    static func loadAllPosts() -> [BlogPost] {
        let fileManager = FileManager.default

        do {
            let files = try fileManager.contentsOfDirectory(atPath: blogDirectory)
            let markdownFiles = files.filter { $0.hasSuffix(".md") }

            var posts: [BlogPost] = []

            for file in markdownFiles {
                let filePath = "\(blogDirectory)/\(file)"
                if let content = try? String(contentsOfFile: filePath, encoding: .utf8),
                   let post = try? BlogPost.parse(from: content) {
                    posts.append(post)
                }
            }
            
            // Sort by date (newest first)
            return posts.sorted { $0.metadata.parsedDate > $1.metadata.parsedDate }
        } catch {
            return []
        }
    }
    
    /// Load a specific blog post by slug
    static func loadPost(slug: String) -> BlogPost? {
        let filePath = "\(blogDirectory)/\(slug).md"
        
        guard let content = try? String(contentsOfFile: filePath, encoding: .utf8),
              let post = try? BlogPost.parse(from: content) else {
            return nil
        }
        
        return post
    }
}
