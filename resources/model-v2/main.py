"""Petit programme qui produit les 16 types d'entree d'une trace D3."""


class Counter:
    def __init__(self):
        self.count = 0

    def add(self, n):
        self.count = self.count + n
        return self.count


def evens(limit):
    for n in range(limit):
        if n % 2 == 0:
            yield n


def main():
    import helper
    counter = Counter()
    values = []
    for n in evens(5):
        values.append(n)
        counter.add(n)
    match len(values):
        case 2:
            label = "two"
        case _:
            label = "many"
    print(label, helper.double(counter.count))
    try:
        helper.fail()
    except ValueError:
        pass
    del label
    raise KeyError("end")


main()
