#include <stdio.h>

#define MAX 10
#define EPS 1e-9

/* 取绝对值，避免依赖 math.h 的 fabs */
double absd(double x)
{
    return x < 0 ? -x : x;
}

/* 打印矩阵；靠近 0 的数按 0 显示，避免出现 -0.000 */
void print_matrix(const char *name, double a[MAX][MAX], int rows, int cols)
{
    int i, j;
    printf("\n%s\n", name);
    for (i = 0; i < rows; i++) {
        printf("  [");
        for (j = 0; j < cols; j++) {
            double v = a[i][j];
            if (absd(v) < EPS) v = 0;
            printf("%9.3f", v);
        }
        printf(" ]\n");
    }
}

/* 初等列变换①：交换第 c1 列和第 c2 列（从 0 开始编号） */
void swap_cols(double a[MAX][MAX], int rows, int c1, int c2)
{
    int i;
    for (i = 0; i < rows; i++) {
        double tmp = a[i][c1];
        a[i][c1] = a[i][c2];
        a[i][c2] = tmp;
    }
}

/* 初等列变换②：第 c 列乘 k（k 不能是 0） */
void scale_col(double a[MAX][MAX], int rows, int c, double k)
{
    int i;
    for (i = 0; i < rows; i++) {
        a[i][c] *= k;
    }
}

/* 初等列变换③：第 target 列加上第 source 列的 k 倍 */
void add_col(double a[MAX][MAX], int rows, int target, int source, double k)
{
    int i;
    for (i = 0; i < rows; i++) {
        a[i][target] += k * a[i][source];
    }
}

int main(void)
{
    int rows, cols;
    int i, j;
    double a[MAX][MAX];   /* 原矩阵，直接在它上面做列变换 */
    double t[MAX][MAX];   /* t 是 a 的转置，在 t 上做行变换来控制列变换 */

    printf("输入行数 列数（1~%d）：", MAX);
    if (scanf("%d %d", &rows, &cols) != 2) {
        printf("输入失败\n");
        return 0;
    }
    if (rows < 1 || rows > MAX || cols < 1 || cols > MAX) {
        printf("行数和列数都要在 1~%d 之间\n", MAX);
        return 0;
    }

    printf("输入 %d 行 %d 列的矩阵：\n", rows, cols);
    for (i = 0; i < rows; i++) {
        for (j = 0; j < cols; j++) {
            if (scanf("%lf", &a[i][j]) != 1) {
                printf("输入失败\n");
                return 0;
            }
            if (absd(a[i][j]) < EPS) a[i][j] = 0;
            t[j][i] = a[i][j];      /* 转置 */
        }
    }

    print_matrix("原矩阵 A：", a, rows, cols);

    int rank = 0;  /* rank 同时是 t 当前的主元行、a 当前的主元列 */
    for (int pc = 0; pc < rows && rank < cols; pc++) {
        /* 1. 在 t 的第 pc 列里找一个绝对值最大的主元（从第 rank 行往下找） */
        int p = -1;
        for (i = rank; i < cols; i++) {
            if (p == -1 || absd(t[i][pc]) > absd(t[p][pc])) {
                p = i;
            }
        }
        if (p == -1 || absd(t[p][pc]) < EPS) {
            continue;              /* 这一列全是 0，换下一列 */
        }

        /* 2. 换主元到第 rank 行，对应 a 的第 rank 列和第 p 列互换 */
        if (p != rank) {
            for (j = 0; j < rows; j++) {
                double tmp = t[rank][j];
                t[rank][j] = t[p][j];
                t[p][j] = tmp;
            }
            swap_cols(a, rows, rank, p);
            printf("\nC%d <-> C%d\n", rank + 1, p + 1);
            print_matrix("现在的 A：", a, rows, cols);
        }

        /* 3. 把主元变成 1：t 的第 rank 行除以 pivot，对应 a 的第 rank 列除以 pivot */
        double pivot = t[rank][pc];
        if (absd(pivot - 1.0) > EPS) {
            for (j = 0; j < rows; j++) {
                t[rank][j] /= pivot;
            }
            scale_col(a, rows, rank, 1.0 / pivot);
            printf("\nC%d <- C%d / %.3f\n", rank + 1, rank + 1, pivot);
            print_matrix("现在的 A：", a, rows, cols);
        }

        /* 4. 把 t 的主元列其他元素消成 0；对应到 a 上，就是其他列减去第 rank 列的若干倍 */
        for (i = 0; i < cols; i++) {
            double f;
            if (i == rank) continue;
            f = t[i][pc];
            if (absd(f) < EPS) continue;

            for (j = 0; j < rows; j++) {
                t[i][j] -= f * t[rank][j];
            }
            add_col(a, rows, i, rank, -f);
            printf("\nC%d <- C%d - (%.3f) C%d\n", i + 1, i + 1, f, rank + 1);
            print_matrix("现在的 A：", a, rows, cols);
        }

        rank++;
    }

    print_matrix("化简结束：列最简形如下", a, rows, cols);
    printf("rank(A) = %d\n", rank);
    return 0;
}
