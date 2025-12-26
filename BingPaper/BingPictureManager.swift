//
//  BingPictureManager.swift
//  BingPaper
//
//  Created by Jingwen Peng on 2015-07-12.
//  Copyright (c) 2015 Jingwen Peng. All rights reserved.
//

import Cocoa

class BingPictureManager {
    let fileManager = FileManager.default
    let urlSession: URLSession
    
    var pastWallpapersRange = 15
    
    init() {
        let configuration = URLSessionConfiguration.default
        configuration.requestCachePolicy = .useProtocolCachePolicy
        configuration.timeoutIntervalForRequest = 15
        self.urlSession = URLSession(configuration: configuration)
    }
    
    fileprivate func buildInfoPath(workDir: String, onDate: String, atRegion: String) -> String {
        if atRegion == "" {
            return "\(workDir)/\(onDate).json"
        }
        return "\(workDir)/\(onDate)_\(atRegion).json"
    }
    
    fileprivate func buildImagePath(workDir: String, onDate: String, atRegion: String) -> String {
        if atRegion == "" {
            return "\(workDir)/\(onDate).jpg"
        }
        return "\(workDir)/\(onDate)_\(atRegion).jpg"
    }
    
    fileprivate func checkAndCreateWorkDirectory(workDir: String) {
        try? fileManager.createDirectory(atPath: workDir, withIntermediateDirectories: true, attributes: nil)
    }
    
    fileprivate func obtainWallpaper(workDir: String, atIndex: Int, atRegion: String, completion: @escaping () -> Void) {
        let baseURL = "http://www.bing.com/HpImageArchive.aspx"
        guard let url = URL(string: "\(baseURL)?format=js&n=1&idx=\(atIndex)&cc=\(atRegion)") else {
            completion()
            return
        }
        
        let task = urlSession.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self, let dataValue = data, error == nil else {
                completion()
                return
            }
            
            let data = try? JSONSerialization.jsonObject(with: dataValue, options: []) as AnyObject
            
            if let objects = data?.value(forKey: "images") as? [NSObject] {
                if let startDateString = objects[0].value(forKey: "startdate") as? String,
                    let urlString = objects[0].value(forKey: "url") as? String {
                    
                    let formatter = DateFormatter()
                    formatter.dateFormat = "yyyyMMdd"
                    if let startDate = formatter.date(from: startDateString) {
                        formatter.dateFormat = "yyyy-MM-dd"
                        let dateString = formatter.string(from: startDate)
                        
                        let infoPath = self.buildInfoPath(workDir: workDir, onDate: dateString, atRegion: atRegion)
                        let imagePath = self.buildImagePath(workDir: workDir, onDate: dateString, atRegion: atRegion)
                        
                        if !self.fileManager.fileExists(atPath: infoPath) {
                            self.checkAndCreateWorkDirectory(workDir: workDir)
                            
                            try? dataValue.write(to: URL(fileURLWithPath: infoPath), options: [.atomic])
                        }
                        
                        if !self.fileManager.fileExists(atPath: imagePath) {
                            self.checkAndCreateWorkDirectory(workDir: workDir)
                            
                            let imageURLString: String
                            if urlString.contains("http://") || urlString.contains("https://") {
                                imageURLString = urlString
                            } else {
                                imageURLString = "https://www.bing.com\(urlString)"
                            }
                            
                            guard let imageURL = URL(string: imageURLString) else {
                                completion()
                                return
                            }
                            
                            let imageTask = self.urlSession.dataTask(with: imageURL) { imageData, imageResponse, imageError in
                                if let imageData = imageData, imageError == nil {
                                    try? imageData.write(to: URL(fileURLWithPath: imagePath), options: [.atomic])
                                }
                                completion()
                            }
                            imageTask.resume()
                            return
                        }
                    }
                }
            }
            completion()
        }
        task.resume()
    }
    
    func fetchWallpapers(workDir: String, atRegin: String, completion: (() -> Void)? = nil) {
        let group = DispatchGroup()
        let indices = Array(-1...pastWallpapersRange)
        
        for index in indices {
            group.enter()
            obtainWallpaper(workDir: workDir, atIndex: index, atRegion: atRegin) {
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion?()
        }
    }
    
    func fetchLastWallpaper(workDir: String, atRegin: String, completion: (() -> Void)? = nil) {
        let group = DispatchGroup()
        let indices = Array(-1...0)
        
        for index in indices {
            group.enter()
            obtainWallpaper(workDir: workDir, atIndex: index, atRegion: atRegin) {
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion?()
        }
    }
    
    func checkWallpaperExist(workDir: String, onDate: String, atRegion: String) -> Bool {
        if fileManager.fileExists(atPath: buildImagePath(workDir: workDir, onDate: onDate, atRegion: atRegion)) {
            return true
        }
        return false
    }
    
    func getWallpaperInfo(workDir: String, onDate: String, atRegion: String) -> (copyright: String, copyrightLink: String) {
        let jsonString = try? String.init(contentsOfFile: buildInfoPath(workDir: workDir, onDate: onDate, atRegion: atRegion))
        
        if let jsonData = jsonString?.data(using: String.Encoding.utf8) {
            let data = try? JSONSerialization.jsonObject(with: jsonData, options: []) as AnyObject
            
            if let objects = data?.value(forKey: "images") as? [NSObject] {
                if let copyrightString = objects[0].value(forKey: "copyright") as? String,
                    let copyrightLinkString = objects[0].value(forKey: "copyrightlink") as? String {
                    return (copyrightString, copyrightLinkString)
                }
            }
        }
        
        return ("", "")
    }
    
    func setWallpaper(workDir: String, onDate: String, atRegion: String) {
        if checkWallpaperExist(workDir: workDir, onDate: onDate, atRegion: atRegion) {
            NSScreen.screens.forEach({ (screen) in
                try? NSWorkspace.shared.setDesktopImageURL(
                    URL(fileURLWithPath: buildImagePath(workDir: workDir, onDate: onDate, atRegion: atRegion)),
                    for: screen,
                    options: [:]
                )
            })
        }
    }
}
