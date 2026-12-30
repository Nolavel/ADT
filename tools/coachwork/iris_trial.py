"""PO-20 concept interlock, in car-local metres. No game state or payments."""
from math import cos, radians


class EyeTrial:
    """Feed consecutive frames from a single side. Return one release pulse."""

    def __init__(self, side, optic):
        self.side = side
        self.origin = optic.translation
        self.axis = optic.col[2].xyz.normalized()
        self.duration = 0.0
        self.answered = False

    def sample(self, dt, eye, gaze, *, parked, unobstructed, allowed):
        if self.answered:
            return False
        ray = eye - self.origin
        aimed = (parked and unobstructed and self.side*eye.x >= 1.91
                 and .85 <= ray.length <= 1.40
                 and self.axis.dot(ray.normalized()) >= cos(radians(14))
                 and gaze.normalized().dot(-ray.normalized()) >= cos(radians(18)))
        self.duration = self.duration+dt if aimed else 0.0
        if self.duration+1e-8 < 1/3:
            return False
        self.answered = True
        return allowed
