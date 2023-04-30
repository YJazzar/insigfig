//
//  DateUtils.swift
//  insigfig
//
//  Created by Yousuf Jazzar on 11/24/22.
//

import Foundation

class DateUtils {
    /// `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ` (Used for decoding dates from rust server)
    public static let iso8601DateFormatter = DateUtils.initDateFormatter()
    /// `yyyy-MM-dd' 'HH-mm-ssZ"` (Use for file path friendly dates)
    public static let dateFileFormatter = DateUtils.initFileDateFormatter()
    /// Example: `April 26, 2023 at 10:10:14 AM CDT`
    private static let prettyFormatter = DateUtils.initPrettyDateFormatter()
    /// `HH-mm [AM/PM]`
    private static let compactFormatter = DateUtils.initCompactDateFormatter()

    /**
     * Given a date in the format of `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ`, returns the date object
     * So far, confirmed that Kratos sends DateTime in this format
     */
    static func strToDate(_ dateStr: String) -> Date? {
        return DateUtils.iso8601DateFormatter.date(from: dateStr)
    }

    /**
     * Returns a date in the format of `yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSZ`
     */
    static func dateToString(_ date: Date) -> String {
        return DateUtils.iso8601DateFormatter.string(from: date)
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

    private static func initDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd' 'HH:mm:ss.SSSSSSSSZ"
        return dateFormatter
    }

    private static func initFileDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX") // set locale to reliable US_POSIX
        dateFormatter.dateFormat = "yyyy-MM-dd' 'HH-mm-ssZ"
        return dateFormatter
    }

    private static func initPrettyDateFormatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .long
        return formatter
    }

    private static func initCompactDateFormatter() -> DateFormatter {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .none
        dateFormatter.timeStyle = .short
        return dateFormatter
    }
}
