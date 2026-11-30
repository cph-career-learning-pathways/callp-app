from student_dashboard.models import ResourceVisit


def record_resource_visit(account, resource):
    """
    Record a resource open for an authenticated account.

    Each open creates a new visit record so that
    repeat visits are retained for analytics.
    """
    return ResourceVisit.objects.create(
        account=account,
        resource=resource,
    )