"""质量门禁：把所有数据质量断言变成 pytest 用例（CI 里直接卡住）。"""

from hr_analytics.quality import run_quality


def test_all_quality_checks_pass(db):
    checks = run_quality(logger=lambda *_: None)
    failed = [c.title for c in checks if not c.passed]
    assert not failed, f"数据质量断言未通过：{failed}"
