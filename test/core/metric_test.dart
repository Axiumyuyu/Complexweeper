import 'package:complexweeper/core/metric.dart';
import 'package:test/test.dart';

void main() {
  group('度规查表完备性', () {
    test('穷举 |a|+|b|<=8：圆 24 种、双曲 39 种、并集 51 种', () {
      var circular = <DisplayValue>{};
      var minkowski = <DisplayValue>{};
      var combinations = 0;
      for (var a = -8; a <= 8; a++) {
        for (var b = -8; b <= 8; b++) {
          if (a.abs() + b.abs() > 8) continue;
          combinations++;
          final c = Metric.display(MetricSigma.circular, a, b);
          final m = Metric.display(MetricSigma.minkowski, a, b);
          expect(c.imaginary, isFalse);
          circular.add(c);
          minkowski.add(m);
        }
      }
      expect(combinations, 145);
      expect(circular.length, 24);
      expect(minkowski.length, 39);
      expect({...circular, ...minkowski}.length, 51);
      expect(Metric.circularDisplays().length, 24);
      expect(Metric.minkowskiDisplays().length, 39);
      expect(Metric.allDisplays().length, 51);
    });

    test('圆复数与双曲显示的若干精确化简', () {
      DisplayValue d(MetricSigma s, int a, int b) => Metric.display(s, a, b);

      // 圆：3²+2²=13 -> √13；4²+2²=20 -> 2√5；6²+2²=40 -> 2√10。
      expect(d(MetricSigma.circular, 3, 2).key, '√13');
      expect(d(MetricSigma.circular, 4, 2).key, '2√5');
      expect(d(MetricSigma.circular, 6, 2).key, '2√10');
      expect(d(MetricSigma.circular, 7, 1).key, '5√2');
      expect(d(MetricSigma.circular, 1, 1).key, '√2');
      expect(d(MetricSigma.circular, 0, 0).key, '0');
      expect(d(MetricSigma.circular, 0, 8).key, '8');
      // 双曲：Q = a² - b²。
      expect(d(MetricSigma.minkowski, 1, 1).isZero, isTrue);
      expect(d(MetricSigma.minkowski, 2, 1).key, '√3');
      expect(d(MetricSigma.minkowski, 1, 2).key, '√3i');
      expect(d(MetricSigma.minkowski, 2, 2).isZero, isTrue);
      expect(d(MetricSigma.minkowski, 4, 2).key, '2√3');
      expect(d(MetricSigma.minkowski, 2, 4).key, '2√3i');
      expect(d(MetricSigma.minkowski, 3, 4).key, '√7i');
      expect(d(MetricSigma.minkowski, 5, 3).key, '4');
      expect(d(MetricSigma.minkowski, 3, 0).key, '3');
    });

    test('圆实集合与需求文档 24 项一致，双曲虚部 19 项', () {
      const circular = {
        '0', '1', '2', '3', '4', '5', '6', '7', '8', '√2', '√5', '√10',
        '√13', '√17', '√26', '√29', '√34', '√37', '2√2', '2√5', '3√2',
        '4√2', '5√2', '2√10',
      };
      expect(Metric.circularDisplays().map((e) => e.key).toSet(), circular);
      const imaginary = {
        'i', '√3i', '2i', '√5i', '√7i', '2√2i', '3i', '2√3i', '√15i',
        '4i', '√21i', '2√6i', '5i', '4√2i', '√35i', '6i', '4√3i', '7i',
        '8i',
      };
      final actualImaginary = Metric.minkowskiDisplays()
          .where((e) => e.imaginary)
          .map((e) => e.key)
          .toSet();
      expect(actualImaginary, imaginary);
      expect(actualImaginary.length, 19);
      final actualReal = Metric.minkowskiDisplays()
          .where((e) => !e.imaginary)
          .map((e) => e.key)
          .toSet();
      expect(actualReal.length, 20);
      final intersection = _circular().intersection(actualReal);
      expect(intersection.length, 12);
      expect({..._circular(), ...actualReal}.length, 32);
    });

    test('越界输入抛 ArgumentError，Q 在 [-64,64]', () {
      expect(() => Metric.display(MetricSigma.circular, 9, 0), throwsArgumentError);
      expect(() => Metric.display(MetricSigma.circular, 8, 1), throwsArgumentError);
      expect(Metric.q(MetricSigma.circular, 8, 0), 64);
      expect(Metric.q(MetricSigma.minkowski, 0, 8), -64);
      expect(Metric.isBlank(0, 0), isTrue);
    });
  });
}

Set<String> _circular() =>
    Metric.circularDisplays().where((e) => !e.imaginary).map((e) => e.key).toSet();
