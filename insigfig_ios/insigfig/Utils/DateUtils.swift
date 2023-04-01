//
//  DateUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Foundation

class DateUtils {
    private static let dateFormatter = DateUtils.initDateFormatter()
    private static let dateFileFormatter = DateUtils.initFileDateFormatter() // For file path friendly dates
    private static let prettyFormatter = DateUtils.initPrettyDateFormatter()
    private static let compactFormatter = DateUtils.initCompactDateFormatter()

    /**
     * Given a date in the format of `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ`, returns the date object
     * So far, confirmed that Kratos sends DateTime in this format
     */
    static func getDateFromStr(_ dateStr: String) -> Date? {
        return DateUtils.dateFormatter.date(from: dateStr)
    }

    /**
     * Returns a date in the format of `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ`
     */
    static func getDateAsStr(_ date: Date) -> String {
        return DateUtils.dateFormatter.string(from: date)
    }

    /**
     * Given a date, formats it like this:
     * `December 25, 2019 at 7:00:00 AM`
     */
    static func prettyPrintDate(_ date: Date) -> String {
        return DateUtils.prettyFormatter.string(from: date)
    }

    static func compactPrintDate(_ date: Date) -> String {
        return DateUtils.compactFormatter.string(from: date)
    }

    static func filePathFriendlyDate(_ date: Date) -> String {
        return DateUtils.dateFileFormatter.string(from: date)
    }

    static func initDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd' 'HH:mm:ss.SSSSSSSSZ"
        return dateFormatter
    }

    static func initFileDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd' 'HH-mm-ssZ"
        return dateFormatter
    }

    static func initPrettyDateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .long
        return formatter
    }

    static func initCompactDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .none
        dateFormatter.timeStyle = .short
        return dateFormatter
    }
}
