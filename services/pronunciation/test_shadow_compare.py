import unittest
from shadow_compare import distance

class ShadowDistanceTests(unittest.TestCase):
    def test_frozen_features_are_compared_without_an_acceptance_decision(self):
        self.assertEqual(distance([[1.,0.],[0.,1.]],[[1.,0.],[0.,1.]]),0)
        self.assertGreater(distance([[1.,0.]],[[0.,1.]]),0)
        with self.assertRaises(ValueError): distance([],[[1.,0.]])
        with self.assertRaises(ValueError): distance([[float('nan'),0]],[[1.,0]])

if __name__=='__main__': unittest.main()
