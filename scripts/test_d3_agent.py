"""Tests of d3_agent.py, run with:  python3 -m unittest test_d3_agent  (from this directory)

The agent is loaded as the collector does: compiled as '<d3-agent>' and executed in a fresh namespace.
"""
import collections
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
AGENT = {}


def setUpModule():
    with open(os.path.join(HERE, "d3_agent.py"), encoding="utf-8") as f:
        exec(compile(f.read(), "<d3-agent>", "exec"), AGENT)
    AGENT["install"](HERE, "project")


def tearDownModule():
    if AGENT.get("_TOOL") is not None:
        sys.monitoring.set_events(AGENT["_TOOL"], 0)
        sys.monitoring.free_tool_id(AGENT["_TOOL"])
    sys.modules.pop("_d3_agent", None)


def step(local_ns, global_ns, **request):
    return json.loads(repr(AGENT["step"](local_ns, global_ns, json.dumps(request))))


class Item:
    calls = 0

    def __init__(self, name, price):
        self.name = name
        self.price = price

    @property
    def price_with_tax(self):
        Item.calls += 1
        return self.price * 1.2

    def __repr__(self):
        Item.calls += 1
        return "never used"


class Weird(list):
    def __getitem__(self, i):
        Item.calls += 1
        return 0


class Slotted:
    __slots__ = ("x",)


class StructureTest(unittest.TestCase):

    def structure(self, o):
        return AGENT["structure"](o)

    def test_builtins_are_literals(self):
        self.assertEqual(self.structure(1.5), "1.5")
        self.assertEqual(self.structure("apple"), "'apple'")
        self.assertEqual(self.structure([1, (2,), {"a": None}]), "[1, (2,), {'a': None}]")
        self.assertEqual(self.structure({"b", "a"}), "set({'a', 'b'})")

    def test_objects_by_their_attributes_without_user_code(self):
        Item.calls = 0
        self.assertEqual(self.structure(Item("apple", 1.5)), "Item(name='apple', price=1.5)")
        self.assertEqual(self.structure([Item("a", 1)]), "[Item(name='a', price=1)]")
        self.assertEqual(Item.calls, 0)

    def test_no_memory_address(self):
        self.assertNotIn("0x", self.structure(object()))
        self.assertEqual(self.structure(KeyError("ghost")), "KeyError('ghost',)")
        self.assertEqual(self.structure(os), "<module os>")

    def test_objects_without_dictionary(self):
        import datetime
        import decimal
        s = Slotted()
        self.assertEqual(self.structure(s), "Slotted()")
        s.x = 4
        self.assertEqual(self.structure(s), "Slotted(x=4)")
        self.assertEqual(self.structure(datetime.date(2026, 11, 24)), "datetime.date(2026, 11, 24)")
        self.assertEqual(self.structure(decimal.Decimal("1.5")), "Decimal('1.5')")
        self.assertEqual(self.structure(range(3)), "range(0, 3)")

    def test_depth_and_size_are_limited(self):
        self.assertEqual(self.structure([[[1]]]), "[[<list>]]")
        self.assertTrue(self.structure(list(range(100))).endswith(", ...]"))
        self.assertLessEqual(len(self.structure("x" * 1000)), 200)


class ReadTest(unittest.TestCase):

    def read(self, expression, local_ns):
        return AGENT["read"](expression, local_ns, {})

    def test_names_attributes_subscripts(self):
        cart = {"items": [Item("a", 1), Item("b", 2)]}
        ns = {"cart": cart, "i": 1, "item": Item("c", 3)}
        self.assertEqual(self.read("item.price", ns)["value"], "3")
        self.assertEqual(self.read("cart['items'][i].name", ns)["value"], "'b'")
        self.assertEqual(self.read("cart['items'][-1].price", ns)["value"], "2")
        self.assertEqual(self.read("item", ns)["class"], "Item")
        self.assertEqual(self.read("item", ns)["hash"], str(id(ns["item"])))

    def test_missing_values(self):
        ns = {"item": Item("c", 3), "d": {}}
        self.assertEqual(self.read("nothing", ns), {"missing": True})
        self.assertEqual(self.read("item.color", ns), {"missing": True})
        self.assertEqual(self.read("d['k']", ns), {"missing": True})

    def test_user_code_is_never_run(self):
        Item.calls = 0
        dd = collections.defaultdict(list)
        ns = {"item": Item("c", 3), "w": Weird([1]), "dd": dd, "f": len}
        self.assertEqual(self.read("item.price_with_tax", ns), {"unreadable": "property"})
        self.assertEqual(self.read("w[0]", ns), {"unreadable": "__getitem__"})
        self.assertEqual(self.read("f(item)", ns), {"unreadable": "Call"})
        self.assertEqual(self.read("dd['k']", ns), {"missing": True})
        self.assertEqual(len(dd), 0, "reading a defaultdict must not insert the key")
        self.assertEqual(Item.calls, 0)

    def test_slots(self):
        s = Slotted()
        self.assertEqual(self.read("s.x", {"s": s}), {"missing": True})
        s.x = 4
        self.assertEqual(self.read("s.x", {"s": s})["value"], "4")


def module_function(a, *rest, key=None, **options):
    return AGENT["receiver"](sys._getframe()), AGENT["arguments"](sys._getframe())


class Shop:
    @staticmethod
    def helper():
        return AGENT["receiver"](sys._getframe())

    def method(self):
        return AGENT["receiver"](sys._getframe())


class ReceiverTest(unittest.TestCase):

    def test_receivers(self):
        shop = Shop()
        self.assertIs(shop.method(), shop)
        self.assertIs(Shop.helper(), Shop)
        receiver, args = module_function(1, 2, key=3, extra=4)
        self.assertIs(receiver, sys.modules[__name__])
        self.assertEqual([name for name, _ in args], ["a", "key", "rest", "options"])
        self.assertEqual(args[0][1]["value"], "1")


class StepTest(unittest.TestCase):

    def test_native_calls_are_recorded(self):
        step({}, {})  # drain what happened before
        data = [3, 1]
        data.append(2)
        len(data)
        answer = step({}, {})
        names = [c["name"] for c in answer["calls"]]
        self.assertIn("list.append", names)
        self.assertIn("len", names)
        append = answer["calls"][names.index("list.append")]
        self.assertEqual(append["recv"]["value"], "[3, 1, 2]")
        self.assertIsNone(append["arg0"])
        self.assertIsNotNone(append["column"])

    def test_values_read_when_the_frame_returns(self):
        def last_statement_is_an_assignment():
            total = 1
            here = {"name": "last_statement_is_an_assignment", "line": sys._getframe().f_lineno + 1}
            step(locals(), globals(), frame=here, watch={"id": 7, "expressions": ["total"]})
            total = total + 41

        last_statement_is_an_assignment()
        answer = step({}, {})
        self.assertEqual(answer["late"]["7"]["total"]["value"], "42")

    def test_call_sites_of_python_calls(self):
        def g(x):
            return x

        def f(x):
            return x

        step({}, {})
        f(g(1))
        answer = step({}, {})
        # (the step() helper of this file is traced too: keep only g and f)
        python = [c for c in answer["calls"] if c["kind"] == "python" and c["name"] in ("g", "f")]
        self.assertEqual([c["name"] for c in python], ["g", "f"])
        self.assertEqual([c["column"] for c in python], [11, 9])

    def test_yields_of_a_tracked_generator(self):
        def numbers():
            here = {"name": "numbers", "line": sys._getframe().f_lineno + 1, "id": "51"}
            step(locals(), globals(), frame=here, call=True)
            yield 1
            yield [2]

        step({}, {})
        self.assertEqual(list(numbers()), [1, [2]])
        answer = step({}, {})
        yields = [c for c in answer["calls"] if c["kind"] == "yield"]
        self.assertEqual([(y["frame"], y["value"]["value"]) for y in yields], [("51", "1"), ("51", "[2]")])
        self.assertEqual(answer["returned"]["51"]["value"], "None")

    def test_return_value_of_a_tracked_frame(self):
        def compute():
            here = {"name": "compute", "line": sys._getframe().f_lineno + 1, "id": "42"}
            step(locals(), globals(), frame=here, call=True)
            return [1, 2]

        compute()
        answer = step({}, {})
        self.assertTrue(answer["tracks_returns"])
        self.assertEqual(answer["returned"]["42"]["value"], "[1, 2]")

    def test_values_read_when_an_exception_leaves_the_frame(self):
        def finally_then_raise():
            try:
                raise ValueError("x")
            finally:
                here = {"name": "finally_then_raise", "line": sys._getframe().f_lineno + 1}
                step(locals(), globals(), frame=here, watch={"id": 8, "expressions": ["r"]})
                r = 0

        with self.assertRaises(ValueError):
            finally_then_raise()
        answer = step({}, {})
        self.assertEqual(answer["late"]["8"]["r"]["value"], "0")

    def test_reads_and_call_description(self):
        def callee(x):
            here = {"name": "callee", "line": sys._getframe().f_lineno + 1}
            return step(locals(), globals(), reads=["x", "y"], call=True, frame=here)

        answer = callee(5)
        self.assertTrue(answer["found_frame"])
        self.assertEqual(answer["reads"]["x"]["value"], "5")
        self.assertEqual(answer["reads"]["y"], {"missing": True})
        self.assertEqual(answer["args"][0][0], "x")
        self.assertEqual(answer["receiver"]["class"], "module")


if __name__ == "__main__":
    unittest.main()
