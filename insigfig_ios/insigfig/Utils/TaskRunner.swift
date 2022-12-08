//
//  TaskRunner.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 12/8/22.
//

import Foundation

struct TaskHelper {
    /** Helps schedule async tasks. */
    static func background(
        delay: Double = 0.0,
        background: (() -> Void)? = nil,
        completion: (() -> Void)? = nil,
        qos level: DispatchQoS.QoSClass = .background)
    {
        // Schedule the background task
        DispatchQueue.global(qos: level).async {
            // Run the background task
            background?()

            // Run the completion task on the main thread once things are done
            if let completion = completion {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    completion()
                }
            }
        }
    }
}
