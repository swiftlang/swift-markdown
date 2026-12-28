/*
 This source file is part of the Swift.org open source project

 Copyright (c) 2021 Apple Inc. and the Swift project authors
 Licensed under Apache License v2.0 with Runtime Library Exception

 See https://swift.org/LICENSE.txt for license information
 See https://swift.org/CONTRIBUTORS.txt for Swift project authors
*/

/// An interface for walking a `Markup` tree without altering it.
public protocol MarkupWalker: MarkupVisitor where Result == Void {}

extension MarkupWalker {
    /// Continue walking by descending in the given element.
    /// 
    /// - Parameter markup: the element whose children the walker should visit.
    public mutating func descendInto(_ markup: Markup) {
        for child in markup.children {
            visit(child)
        }
    }
    public mutating func defaultVisit(_ markup: Markup) {
        descendInto(markup)
    }
}

/// A frame of an ``IterativeMarkupWalker``'s traversal: an element whose children are being visited.
struct MarkupWalkerFrame<Walker> {
    /// The children that haven't been visited yet.
    var remainingChildren: AnyIterator<Markup>

    /// The work to do once all of the children, and all of their descendants, have been visited.
    let completion: ((inout Walker) -> Void)?
}

/// A `MarkupWalker` that keeps track of its position in the tree on the heap instead of the call stack,
/// so that deeply nested markup can't overflow the call stack.
///
/// While a traversal is in progress, `descendInto` only schedules the children to be visited after the
/// current visit method returns. For this reason, visit methods must call `descendInto` last, and pass any
/// work that needs to happen after visiting the children as the `completion`.
protocol IterativeMarkupWalker: MarkupWalker {
    /// The elements whose children are currently being visited, from the outermost to the innermost.
    var frames: [MarkupWalkerFrame<Self>] { get set }
}

extension IterativeMarkupWalker {
    /// Visit the children of the given element.
    mutating func descendInto(_ markup: Markup) {
        descendInto(markup.children, completion: nil)
    }

    /// Visit the children of the given element, and then call `completion`.
    mutating func descendInto(_ markup: Markup, completion: @escaping (inout Self) -> Void) {
        descendInto(markup.children, completion: completion)
    }

    /// Visit the given sibling elements, and then call `completion`.
    mutating func descendInto<Children: Sequence>(_ children: Children, completion: ((inout Self) -> Void)?) where Children.Element == Markup {
        let isOutermost = frames.isEmpty
        frames.append(MarkupWalkerFrame(remainingChildren: AnyIterator(children.makeIterator()), completion: completion))

        guard isOutermost else {
            // The loop below, further up the call stack, will visit the children.
            return
        }

        while let frame = frames.last {
            if let child = frame.remainingChildren.next() {
                visit(child)
            } else {
                frames.removeLast()
                frame.completion?(&self)
            }
        }
    }
}
