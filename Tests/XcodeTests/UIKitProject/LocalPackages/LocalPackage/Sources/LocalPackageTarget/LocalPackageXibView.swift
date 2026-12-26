import LocalPackageDependency
import UIKit

public final class LocalPackageXibView: UIView {
    @IBOutlet private var button: UIButton!
    @IBOutlet private var unusedOutlet: UILabel!

    public static func make() -> LocalPackageXibView? {
        _ = LocalPackageDependencyXibView.make()
        return Bundle.module.loadNibNamed("LocalPackageXibView", owner: nil)?.first as? LocalPackageXibView
    }

    @IBAction private func click(_ sender: Any) {}

    @IBAction private func unusedAction(_ sender: Any) {}
}
