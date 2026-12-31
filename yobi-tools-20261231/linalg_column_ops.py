from fractions import Fraction


def fmt(x):
    """Fraction 转成好看的字符串：整数就直接显示，分数显示成 a/b。"""
    if x.denominator == 1:
        return str(x.numerator)
    return f"{x.numerator}/{x.denominator}"


def print_matrix(name, m):
    print(f"\n{name}")
    for row in m:
        print("  [ " + "  ".join(f"{fmt(x):>6}" for x in row) + " ]")


def read_matrix():
    while True:
        try:
            rows, cols = map(int, input("输入行数 列数（例如 2 3）：").split())
            if rows > 0 and cols > 0:
                break
        except ValueError:
            pass
        print("要输入两个正整数，比如 2 3")

    print(f"输入 {rows} 行 {cols} 列的矩阵（整数、小数或分数都行，例如 1 -2 1/2）：")
    a = []
    for i in range(rows):
        while True:
            parts = input(f"第 {i + 1} 行：").replace(",", " ").split()
            if len(parts) != cols:
                print(f"这一行要有 {cols} 个数，再输一次")
                continue
            try:
                a.append([Fraction(x) for x in parts])
                break
            except (ValueError, ZeroDivisionError):
                print("格式不对，再输一次（例如 1 -2 1/2）")
    return a


def main():
    a = read_matrix()
    rows = len(a)
    cols = len(a[0])

    # t 是 a 的转置。对 t 做行变换时，同步对 a 做对应的列变换。
    t = [[a[i][j] for i in range(rows)] for j in range(cols)]
    print_matrix("原矩阵 A：", a)

    rank = 0
    for pc in range(rows):
        if rank >= cols:
            break

        # 1. 在 t 的第 pc 列里，从第 rank 行往下找一个非零主元
        p = -1
        for i in range(rank, cols):
            if t[i][pc] != 0 and (p == -1 or abs(t[i][pc]) > abs(t[p][pc])):
                p = i
        if p == -1:
            continue  # 这一列全 0，看下一列

        # 2. 换主元到第 rank 行；对应 a 里交换第 rank 列和第 p 列
        if p != rank:
            t[rank], t[p] = t[p], t[rank]
            for r in range(rows):
                a[r][rank], a[r][p] = a[r][p], a[r][rank]
            print(f"\nC{rank + 1} <-> C{p + 1}")
            print_matrix("现在的 A：", a)

        # 3. 主元化 1：t 的这行除以 pivot；对应 a 的这列除以 pivot
        pivot = t[rank][pc]
        if pivot != 1:
            t[rank] = [x / pivot for x in t[rank]]
            for r in range(rows):
                a[r][rank] /= pivot
            print(f"\nC{rank + 1} <- C{rank + 1} / ({fmt(pivot)})")
            print_matrix("现在的 A：", a)

        # 4. 把 t 的主元列其余位置消成 0；对应 a 里其他列减去主元列的若干倍
        for i in range(cols):
            if i == rank:
                continue
            f = t[i][pc]
            if f == 0:
                continue
            t[i] = [t[i][j] - f * t[rank][j] for j in range(rows)]
            for r in range(rows):
                a[r][i] -= f * a[r][rank]
            print(f"\nC{i + 1} <- C{i + 1} - ({fmt(f)}) * C{rank + 1}")
            print_matrix("现在的 A：", a)

        rank += 1

    print_matrix("化简结束：列最简形如下", a)
    print(f"\nrank(A) = {rank}")


if __name__ == "__main__":
    main()
