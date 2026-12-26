import UIKit

public final class LocalPackageDependencyXibView: UIView {
    @IBOutlet private var button: UIButton!
    @IBOutlet private var unusedOutlet: UILabel!

    public static func make() -> LocalPackageDependencyXibView? {
        Bundle.module.loadNibNamed("LocalPackageDependencyXibView", owner: nil)?.first as? LocalPackageDependencyXibView
    }

    @IBAction private func click(_ sender: Any) {}

    @IBAction private func unusedAction(_ sender: Any) {}
}
