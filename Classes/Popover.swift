//
//  Popover.swift
//  Popover
//
//  Created by corin8823 on 8/16/15.
//  Copyright (c) 2015 corin8823. All rights reserved.
//

import Foundation
import UIKit

public enum PopoverOption {
  case arrowSize(CGSize)
  case animationIn(TimeInterval)
  case animationOut(TimeInterval)
  case cornerRadius(CGFloat)
  case sideEdge(CGFloat)
  case blackOverlayColor(UIColor)
  case overlayBlur(UIBlurEffect.Style)
  case type(PopoverType)
  case color(UIColor)
  case dismissOnBlackOverlayTap(Bool)
  case showBlackOverlay(Bool)
}

@objc public enum PopoverType: Int {
    case up
    case down
}

open class Popover: UIView {

  // custom property
  open var arrowSize: CGSize = CGSize(width: 16.0, height: 10.0)
  open var animationIn: TimeInterval = 0.6
  open var animationOut: TimeInterval = 0.3
  open var cornerRadius: CGFloat = 6.0
  open var sideEdge: CGFloat = 20.0
  open var popoverType: PopoverType = .down
  open var blackOverlayColor: UIColor = UIColor(white: 0.0, alpha: 0.2)
  open var overlayBlur: UIBlurEffect?
  @objc dynamic var popoverColor: UIColor = UIColor.secondarySystemBackground
  open var dismissOnBlackOverlayTap: Bool = true
  open var showBlackOverlay: Bool = true
  open var highlightFromView: Bool = false
  open var highlightCornerRadius: CGFloat = 0

  // Liquid glass appearance (iOS 26+)
  // When enabled, we render a masked blur with a subtle glossy highlight and a translucent border.
  open var useLiquidGlassStyle: Bool = false
  private var materialView: UIVisualEffectView?
  private var vibrancyView: UIVisualEffectView?
  private var glossLayer: CAGradientLayer?
  private var borderLayer: CAShapeLayer?

  // custom closure
  open var willShowHandler: (() -> ())?
  open var willDismissHandler: (() -> ())?
  open var didShowHandler: (() -> ())?
  open var didDismissHandler: (() -> ())?

  fileprivate var blackOverlay: UIControl = UIControl()
  fileprivate var containerView: UIView!
  fileprivate var contentView: UIView!
  fileprivate var contentViewFrame: CGRect!
  fileprivate var arrowShowPoint: CGPoint!

  public init() {
    super.init(frame: CGRect.zero)
    self.backgroundColor = UIColor.clear
    self.accessibilityViewIsModal = true
    if #available(iOS 26.0, *) {
        self.useLiquidGlassStyle = true
    }
  }

  public init(showHandler: (() -> ())?, dismissHandler: (() -> ())?) {
    super.init(frame: CGRect.zero)
    self.backgroundColor = UIColor.clear
    self.didShowHandler = showHandler
    self.didDismissHandler = dismissHandler
    self.accessibilityViewIsModal = true
    if #available(iOS 26.0, *) {
        self.useLiquidGlassStyle = true
    }
  }

  public init(options: [PopoverOption]?, showHandler: (() -> ())? = nil, dismissHandler: (() -> ())? = nil) {
    super.init(frame: CGRect.zero)
    self.backgroundColor = UIColor.clear
    self.setOptions(options)
    self.didShowHandler = showHandler
    self.didDismissHandler = dismissHandler
    self.accessibilityViewIsModal = true
    if #available(iOS 26.0, *) {
        self.useLiquidGlassStyle = true
    }
  }

  fileprivate func setOptions(_ options: [PopoverOption]?){
    if let options = options {
      for option in options {
        switch option {
        case let .arrowSize(value):
          self.arrowSize = value
        case let .animationIn(value):
          self.animationIn = value
        case let .animationOut(value):
          self.animationOut = value
        case let .cornerRadius(value):
          self.cornerRadius = value
        case let .sideEdge(value):
          self.sideEdge = value
        case let .blackOverlayColor(value):
          self.blackOverlayColor = value
        case let .overlayBlur(style):
          self.overlayBlur = UIBlurEffect(style: style)
        case let .type(value):
          self.popoverType = value
        case let .color(value):
          self.popoverColor = value
        case let .dismissOnBlackOverlayTap(value):
          self.dismissOnBlackOverlayTap = value
        case let .showBlackOverlay(value):
            self.showBlackOverlay = value
        }
      }
    }
  }

  required public init?(coder aDecoder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  fileprivate func create() {
    var frame = self.contentView.frame
    frame.origin.x = self.arrowShowPoint.x - frame.size.width * 0.5

    var sideEdge: CGFloat = 0.0
    if frame.size.width < self.containerView.frame.size.width {
      sideEdge = self.sideEdge
    }

    let outerSideEdge = frame.maxX - self.containerView.bounds.size.width
    if outerSideEdge > 0 {
      frame.origin.x -= (outerSideEdge + sideEdge)
    } else {
      if frame.minX < 0 {
        frame.origin.x += abs(frame.minX) + sideEdge
      }
    }
    self.frame = frame

    let arrowPoint = self.containerView.convert(self.arrowShowPoint, to: self)
    var anchorPoint: CGPoint
    switch self.popoverType {
    case .up:
      frame.origin.y = self.arrowShowPoint.y - frame.height - self.arrowSize.height
      anchorPoint = CGPoint(x: arrowPoint.x / frame.size.width, y: 1)
    case .down:
      frame.origin.y = self.arrowShowPoint.y
      anchorPoint = CGPoint(x: arrowPoint.x / frame.size.width, y: 0)
    }

    if self.arrowSize == .zero {
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
    }

    let lastAnchor = self.layer.anchorPoint
    self.layer.anchorPoint = anchorPoint
    let x = self.layer.position.x + (anchorPoint.x - lastAnchor.x) * self.layer.bounds.size.width
    let y = self.layer.position.y + (anchorPoint.y - lastAnchor.y) * self.layer.bounds.size.height
    self.layer.position = CGPoint(x: x, y: y)

    frame.size.height += self.arrowSize.height
    self.frame = frame
  }

  fileprivate func createHighlightLayer(fromView: UIView, inView: UIView) {
    let path = UIBezierPath(rect: inView.bounds)
    let highlightRect = inView.convert(fromView.frame, from: fromView.superview)
    let highlightPath = UIBezierPath(roundedRect: highlightRect, cornerRadius: self.highlightCornerRadius)
    path.append(highlightPath)
    path.usesEvenOddFillRule = true

    let fillLayer = CAShapeLayer()
    fillLayer.path = path.cgPath
    fillLayer.fillRule = CAShapeLayerFillRule.evenOdd
    fillLayer.fillColor = self.blackOverlayColor.cgColor
    self.blackOverlay.layer.addSublayer(fillLayer)
  }

  open func showAsDialog(_ contentView: UIView) {
      guard let windowScene = contentView.scene as? UIWindowScene ?? UIApplication.shared.connectedScenes.first as? UIWindowScene, let window = windowScene.windows.first else {return}
      self.showAsDialog(contentView, inView: window)
  }

  open func showAsDialog(_ contentView: UIView, inView: UIView) {
    self.arrowSize = .zero
    let point = CGPoint(x: inView.center.x,
                        y: inView.center.y - contentView.frame.height / 2)
    self.show(contentView, point: point, inView: inView)
  }

  open func show(_ contentView: UIView, fromView: UIView) {
      guard let windowScene = fromView.scene as? UIWindowScene, let window = windowScene.windows.first else {return}
      self.show(contentView, fromView: fromView, inView: window)
  }

  open func show(_ contentView: UIView, fromView: UIView, inView: UIView) {
    let point: CGPoint
    switch self.popoverType {
    case .up:
        point = inView.convert(CGPoint(x: fromView.frame.origin.x + (fromView.frame.size.width / 2), y: fromView.frame.origin.y), from: fromView.superview)
    case .down:
        point = inView.convert(CGPoint(x: fromView.frame.origin.x + (fromView.frame.size.width / 2), y: fromView.frame.origin.y + fromView.frame.size.height), from: fromView.superview)
    }

    if self.highlightFromView {
        self.createHighlightLayer(fromView: fromView, inView: inView)
    }

    self.show(contentView, point: point, inView: inView)
  }

  open func show(_ contentView: UIView, point: CGPoint) {
      guard let windowScene = contentView.scene as? UIWindowScene ?? UIApplication.shared.connectedScenes.first as? UIWindowScene, let window = windowScene.windows.first else {return}
      self.show(contentView, point: point, inView: window)
  }

  open func show(_ contentView: UIView, point: CGPoint, inView: UIView) {
    if showBlackOverlay {
        self.blackOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.blackOverlay.frame = inView.bounds

        if let overlayBlur = self.overlayBlur {
          let effectView = UIVisualEffectView(effect: overlayBlur)
          effectView.frame = self.blackOverlay.bounds
          effectView.isUserInteractionEnabled = false
          self.blackOverlay.addSubview(effectView)
        } else {
          if !self.highlightFromView {
            self.blackOverlay.backgroundColor = self.blackOverlayColor
          }
          self.blackOverlay.alpha = 0
        }

        inView.addSubview(self.blackOverlay)
        
        if self.dismissOnBlackOverlayTap {
            self.blackOverlay.addTarget(self, action: #selector(Popover.dismiss), for: .touchUpInside)
        }
    }

    self.containerView = inView
    self.contentView = contentView
    self.contentView.backgroundColor = UIColor.clear
    self.contentView.layer.cornerRadius = self.cornerRadius
    self.contentView.layer.masksToBounds = true
    self.arrowShowPoint = point
    self.show()
  }

  fileprivate func show() {
    self.setNeedsDisplay()
    switch self.popoverType {
    case .up:
      self.contentView.frame.origin.y = 0.0
    case .down:
      self.contentView.frame.origin.y = self.arrowSize.height
    }
    self.addSubview(self.contentView)
    self.containerView.addSubview(self)

    self.create()

    // Configure liquid glass after frame and anchor are computed
    self.configureLiquidGlassIfNeeded()
    self.updateLiquidGlassMask()

    self.transform = CGAffineTransform(scaleX: 0.0, y: 0.0)
	self.willShowHandler?()
    UIView.animate(withDuration: self.animationIn, delay: 0,
      usingSpringWithDamping: 0.7,
      initialSpringVelocity: 3,
      options: UIView.AnimationOptions(),
      animations: {
        self.transform = CGAffineTransform.identity
      }){ _ in
        self.didShowHandler?()
    }
    UIView.animate(withDuration: self.animationIn / 3,
      delay: 0,
      options: .curveLinear,
      animations: { 
        self.blackOverlay.alpha = 1
      }, completion: { _ in
    })
  }

  // Keep masks and subviews in sync with bounds changes (e.g., rotations)
  open override func layoutSubviews() {
    super.layoutSubviews()
    self.materialView?.frame = self.bounds
    self.vibrancyView?.frame = self.materialView?.bounds ?? .zero
    self.glossLayer?.frame = self.materialView?.bounds ?? .zero
    self.updateLiquidGlassMask()
  }
  
  open override func accessibilityPerformEscape() -> Bool {
    self.dismiss()
    return true
  }

  @objc open func dismiss() {
    if self.superview != nil {
      self.willDismissHandler?()
      UIView.animate(withDuration: self.animationOut, delay: 0,
        options: UIView.AnimationOptions(),
        animations: {
          self.transform = CGAffineTransform(scaleX: 0.0001, y: 0.0001)
          self.blackOverlay.alpha = 0
        }){ _ in
          self.contentView.removeFromSuperview()
          self.blackOverlay.removeFromSuperview()
          self.removeFromSuperview()
          self.transform = CGAffineTransform.identity
          self.didDismissHandler?()
      }
    }
  }

  override open func draw(_ rect: CGRect) {
    super.draw(rect)
    // When using the liquid glass style we rely on masked blur + layers, so skip solid fill.
    if self.useLiquidGlassStyle {
        return
    }
    let arrow = UIBezierPath()
    let color = self.popoverColor
    let arrowPoint = self.containerView.convert(self.arrowShowPoint, to: self)
    switch self.popoverType {
    case .up:
      arrow.move(to: CGPoint(x: arrowPoint.x, y: self.bounds.height))
      arrow.addLine(
        to: CGPoint(
          x: arrowPoint.x - self.arrowSize.width * 0.5,
          y: isCornerLeftArrow() ? self.arrowSize.height : self.bounds.height - self.arrowSize.height
        )
      )

      arrow.addLine(to: CGPoint(x: self.cornerRadius, y: self.bounds.height - self.arrowSize.height))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.cornerRadius,
          y: self.bounds.height - self.arrowSize.height - self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(90),
        endAngle: self.radians(180),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: 0, y: self.cornerRadius))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.cornerRadius,
          y: self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(180),
        endAngle: self.radians(270),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: self.bounds.width - self.cornerRadius, y: 0))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.bounds.width - self.cornerRadius,
          y: self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(270),
        endAngle: self.radians(0),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: self.bounds.width, y: self.bounds.height - self.arrowSize.height - self.cornerRadius))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.bounds.width - self.cornerRadius,
          y: self.bounds.height - self.arrowSize.height - self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(0),
        endAngle: self.radians(90),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: arrowPoint.x + self.arrowSize.width * 0.5,
        y: isCornerRightArrow() ? self.arrowSize.height : self.bounds.height - self.arrowSize.height))

    case .down:
      arrow.move(to: CGPoint(x: arrowPoint.x, y: 0))
      arrow.addLine(
        to: CGPoint(
          x: arrowPoint.x + self.arrowSize.width * 0.5,
          y: isCornerRightArrow() ? self.arrowSize.height + self.bounds.height : self.arrowSize.height
        ))

      arrow.addLine(to: CGPoint(x: self.bounds.width - self.cornerRadius, y: self.arrowSize.height))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.bounds.width - self.cornerRadius,
          y: self.arrowSize.height + self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(270.0),
        endAngle: self.radians(0),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: self.bounds.width, y: self.bounds.height - self.cornerRadius))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.bounds.width - self.cornerRadius,
          y: self.bounds.height - self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(0),
        endAngle: self.radians(90),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: 0, y: self.bounds.height))
      arrow.addArc(
        withCenter: CGPoint(
          x: self.cornerRadius,
          y: self.bounds.height - self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(90),
        endAngle: self.radians(180),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: 0, y: self.arrowSize.height + self.cornerRadius))
      arrow.addArc(
        withCenter: CGPoint(x: self.cornerRadius,
          y: self.arrowSize.height + self.cornerRadius
        ),
        radius: self.cornerRadius,
        startAngle: self.radians(180),
        endAngle: self.radians(270),
        clockwise: true)

      arrow.addLine(to: CGPoint(x: arrowPoint.x - self.arrowSize.width * 0.5,
        y: isCornerLeftArrow() ? self.arrowSize.height + self.bounds.height : self.arrowSize.height))
    }

    color.setFill()
    arrow.fill()
  }

  // MARK: - Liquid Glass internals

  private func configureLiquidGlassIfNeeded() {
    guard self.useLiquidGlassStyle else {
        // Clean up if previously configured
        self.materialView?.removeFromSuperview()
        self.materialView = nil
        self.vibrancyView = nil
        self.glossLayer?.removeFromSuperlayer()
        self.glossLayer = nil
        self.borderLayer?.removeFromSuperlayer()
        self.borderLayer = nil
        return
    }

      if self.materialView == nil {
          
          if #available(iOS 26.0, *) {
              
              let glassEffect = UIGlassEffect()
              glassEffect.isInteractive = true
              
              let materialView = UIVisualEffectView(effect: glassEffect)
              materialView.frame = self.bounds
              materialView.isUserInteractionEnabled = false
              self.insertSubview(materialView, belowSubview: self.contentView)
              self.materialView = materialView
              
              UIView.animate {
                  materialView.effect = glassEffect
                  materialView.cornerConfiguration = .uniformCorners(radius: .fixed(20.0))
              }
          } else {
              // Choose an Apple system material for a glassy look
              let effect: UIBlurEffect
              if #available(iOS 15.0, *) {
                  effect = UIBlurEffect(style: .systemChromeMaterial)
              } else {
                  effect = UIBlurEffect(style: .light)
              }
              let materialView = UIVisualEffectView(effect: effect)
              materialView.frame = self.bounds
              materialView.isUserInteractionEnabled = false
              self.insertSubview(materialView, belowSubview: self.contentView)
              self.materialView = materialView
              
              // Vibrancy for labels/icons inside content when using clear backgrounds
              if #available(iOS 15.0, *) {
                  let vibrancy = UIVibrancyEffect(blurEffect: effect)
                  let vibrancyView = UIVisualEffectView(effect: vibrancy)
                  vibrancyView.frame = materialView.bounds
                  vibrancyView.isUserInteractionEnabled = false
                  materialView.contentView.addSubview(vibrancyView)
                  self.vibrancyView = vibrancyView
              }
              
              // Subtle top gloss highlight
              let gloss = CAGradientLayer()
              gloss.colors = [
                UIColor(white: 1.0, alpha: 0.28).cgColor,
                UIColor(white: 1.0, alpha: 0.10).cgColor,
                UIColor(white: 1.0, alpha: 0.00).cgColor
              ]
              gloss.locations = [0.0, 0.15, 0.40]
              gloss.startPoint = CGPoint(x: 0.5, y: 0.0)
              gloss.endPoint = CGPoint(x: 0.5, y: 1.0)
              gloss.frame = materialView.bounds
              materialView.contentView.layer.addSublayer(gloss)
              self.glossLayer = gloss
              
              // Translucent border for definition
              let border = CAShapeLayer()
              border.lineWidth = 1.0
              border.fillColor = UIColor.clear.cgColor
              border.strokeColor = UIColor.label.withAlphaComponent(0.08).cgColor
              materialView.layer.addSublayer(border)
              self.borderLayer = border
          }
      }
  }

  private func updateLiquidGlassMask() {
    guard let materialView = self.materialView, self.useLiquidGlassStyle else { return }
    let path = self.popoverShapePath()

    // Mask material and its content to the popover shape
    let mask = CAShapeLayer()
    mask.path = path.cgPath
    materialView.layer.mask = mask

    // Border follows the same path
    self.borderLayer?.path = path.cgPath
  }

  // Rebuilds the bezier path used to render the popover (rounded rect + arrow)
  private func popoverShapePath() -> UIBezierPath {
    let arrowPoint = self.containerView.convert(self.arrowShowPoint, to: self)
    let path = UIBezierPath()

    switch self.popoverType {
    case .up:
        path.move(to: CGPoint(x: arrowPoint.x, y: self.bounds.height))
        path.addLine(to: CGPoint(x: arrowPoint.x - self.arrowSize.width * 0.5,
                                 y: isCornerLeftArrow() ? self.arrowSize.height : self.bounds.height - self.arrowSize.height))
        path.addLine(to: CGPoint(x: self.cornerRadius, y: self.bounds.height - self.arrowSize.height))
        path.addArc(withCenter: CGPoint(x: self.cornerRadius,
                                        y: self.bounds.height - self.arrowSize.height - self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(90),
                    endAngle: self.radians(180),
                    clockwise: true)

        path.addLine(to: CGPoint(x: 0, y: self.cornerRadius))
        path.addArc(withCenter: CGPoint(x: self.cornerRadius, y: self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(180),
                    endAngle: self.radians(270),
                    clockwise: true)

        path.addLine(to: CGPoint(x: self.bounds.width - self.cornerRadius, y: 0))
        path.addArc(withCenter: CGPoint(x: self.bounds.width - self.cornerRadius, y: self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(270),
                    endAngle: self.radians(0),
                    clockwise: true)

        path.addLine(to: CGPoint(x: self.bounds.width, y: self.bounds.height - self.arrowSize.height - self.cornerRadius))
        path.addArc(withCenter: CGPoint(x: self.bounds.width - self.cornerRadius,
                                        y: self.bounds.height - self.arrowSize.height - self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(0),
                    endAngle: self.radians(90),
                    clockwise: true)

        path.addLine(to: CGPoint(x: arrowPoint.x + self.arrowSize.width * 0.5,
                                  y: isCornerRightArrow() ? self.arrowSize.height : self.bounds.height - self.arrowSize.height))

    case .down:
        path.move(to: CGPoint(x: arrowPoint.x, y: 0))
        path.addLine(to: CGPoint(x: arrowPoint.x + self.arrowSize.width * 0.5,
                                 y: isCornerRightArrow() ? self.arrowSize.height + self.bounds.height : self.arrowSize.height))
        path.addLine(to: CGPoint(x: self.bounds.width - self.cornerRadius, y: self.arrowSize.height))
        path.addArc(withCenter: CGPoint(x: self.bounds.width - self.cornerRadius, y: self.arrowSize.height + self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(270.0),
                    endAngle: self.radians(0),
                    clockwise: true)

        path.addLine(to: CGPoint(x: self.bounds.width, y: self.bounds.height - self.cornerRadius))
        path.addArc(withCenter: CGPoint(x: self.bounds.width - self.cornerRadius, y: self.bounds.height - self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(0),
                    endAngle: self.radians(90),
                    clockwise: true)

        path.addLine(to: CGPoint(x: 0, y: self.bounds.height))
        path.addArc(withCenter: CGPoint(x: self.cornerRadius, y: self.bounds.height - self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(90),
                    endAngle: self.radians(180),
                    clockwise: true)

        path.addLine(to: CGPoint(x: 0, y: self.arrowSize.height + self.cornerRadius))
        path.addArc(withCenter: CGPoint(x: self.cornerRadius, y: self.arrowSize.height + self.cornerRadius),
                    radius: self.cornerRadius,
                    startAngle: self.radians(180),
                    endAngle: self.radians(270),
                    clockwise: true)

        path.addLine(to: CGPoint(x: arrowPoint.x - self.arrowSize.width * 0.5,
                                  y: isCornerLeftArrow() ? self.arrowSize.height + self.bounds.height : self.arrowSize.height))
    }

    path.close()
    return path
  }

  fileprivate func isCornerLeftArrow() -> Bool {
    return self.arrowShowPoint.x == self.frame.origin.x
  }

  fileprivate func isCornerRightArrow() -> Bool {
    return self.arrowShowPoint.x == self.frame.origin.x + self.bounds.width
  }

  fileprivate func radians(_ degrees: CGFloat) -> CGFloat {
    return CGFloat.pi * degrees / 180
  }
    
    open override func tintColorDidChange() {
        self.setNeedsDisplay()
    }
    
}
